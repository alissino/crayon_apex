create or replace package k_xml_gerador as

  type typ_vt_parametros is table of varchar2(4000) index by varchar2(128);

  -- gera o XML do layout com os parâmetros informados (nome => valor)
  function f_gerar_xml(prm_cd_layout     in number,
                       prm_vt_parametros in typ_vt_parametros) 
    return clob;

  -- atalho com um único parâmetro
  function f_gerar_xml(prm_cd_layout in number,
                       prm_ds_nome   in varchar2,
                       prm_ds_valor  in varchar2) 
    return clob;

  -- atalho sem parâmetros
  function f_gerar_xml(prm_cd_layout in number) 
    return clob;

  -- dígito verificador (módulo 11) dos 43 primeiros dígitos da chave da NF-e
  function f_dv_nfe(prm_ds_chave in varchar2) return varchar2;

end k_xml_gerador;
/
create or replace package body k_xml_gerador as

  cns_max_sql constant pls_integer  := 32767;
  cns_nls_num constant varchar2(40) := 'NLS_NUMERIC_CHARACTERS=''.,''';

  -- valor tipado do contexto: N = número, D = data, V = texto
  type typ_rc_valor is record (
    tp varchar2(1),
    vc varchar2(4000),
    nr number,
    dt date
  );
  type typ_vt_ctx is table of typ_rc_valor index by varchar2(128);

  type typ_rc_coluna is record (nome varchar2(128), tp varchar2(1));
  type typ_vt_colunas is table of typ_rc_coluna index by pls_integer;

  type typ_vt_nomes is table of boolean index by varchar2(128);

  aux_vt_ctx      typ_vt_ctx;
  aux_bl_indentar boolean       := false;
  aux_ds_fuso     varchar2(10)  := '-03:00';

  -- ===================================================================
  -- utilitários de texto / LOB
  -- ===================================================================
  function f_nulo(prm_ds_valor in typ_rc_valor) 
    return boolean 
    is
    begin
      if prm_ds_valor.tp = 'N' then
        return prm_ds_valor.nr is null;
      elsif prm_ds_valor.tp = 'D' then
        return prm_ds_valor.dt is null;
      end if;
      return prm_ds_valor.vc is null;
    end f_nulo;

  function f_ident(prm_nr_nivel in pls_integer) 
    return varchar2 
    is
    begin
      if aux_bl_indentar then
        return chr(10) || rpad(' ', 2 * prm_nr_nivel, ' ');
      end if;
      return null;
    end f_ident;

  function f_esc(prm_ds_txt      in varchar2, 
                 prm_bl_atributo in boolean default false) 
    return varchar2 
    is
      aux_ds_txt varchar2(32767) := prm_ds_txt;
    begin
      aux_ds_txt := replace(aux_ds_txt, '&', '&amp;');
      aux_ds_txt := replace(aux_ds_txt, '<', '&lt;');
      aux_ds_txt := replace(aux_ds_txt, '>', '&gt;');
      if prm_bl_atributo then
        aux_ds_txt := replace(aux_ds_txt, '"', '&quot;');
      end if;
      return aux_ds_txt;
    end f_esc;

  procedure p_add_txt(prm_ds_dest in out nocopy clob, 
                      prm_ds_txt  in varchar2) 
    is
    begin
      if prm_ds_txt is not null then
        dbms_lob.writeappend(prm_ds_dest, length(prm_ds_txt), prm_ds_txt);
      end if;
    end p_add_txt;

  procedure p_add_clob(prm_ds_dest in out nocopy clob, 
                       prm_ds_src  in clob) 
    is
    begin
      if prm_ds_src is not null and dbms_lob.getlength(prm_ds_src) > 0 then
        dbms_lob.append(prm_ds_dest, prm_ds_src);
      end if;
    end p_add_clob;

  procedure p_libera(prm_ds_lob in out nocopy clob) 
    is
    begin
      if prm_ds_lob is not null and dbms_lob.istemporary(prm_ds_lob) = 1 then
        dbms_lob.freetemporary(prm_ds_lob);
      end if;
    end p_libera;

  function f_limpa_sql(prm_ds_sql in clob) 
    return varchar2 
    is
      aux_ds_sql varchar2(32767);
    begin
      if prm_ds_sql is null then
        return null;
      end if;
      if dbms_lob.getlength(prm_ds_sql) > cns_max_sql then
        raise_application_error(-20100, 'SQL excede ' || cns_max_sql || ' caracteres.');
      end if;
      aux_ds_sql := dbms_lob.substr(prm_ds_sql, cns_max_sql, 1);
      return regexp_replace(aux_ds_sql, '[;/[:space:]]+$', '');
    end f_limpa_sql;

  -- ===================================================================
  -- execução dinâmica (DBMS_SQL) com binds vindos do contexto
  -- ===================================================================
  procedure p_vincula(prm_cursor in integer, 
                      prm_ds_sql in varchar2) 
    is
      aux_nr_index  pls_integer := 0;
      aux_ds_nome   varchar2(128);
      aux_vt_vistos typ_vt_nomes;
    begin
      loop
        aux_nr_index := aux_nr_index + 1;
        aux_ds_nome := regexp_substr(prm_ds_sql, ':([A-Za-z][A-Za-z0-9_$#]*)', 1, aux_nr_index, null, 1);
        exit when aux_ds_nome is null;
        aux_ds_nome := upper(aux_ds_nome);
        if not aux_vt_vistos.exists(aux_ds_nome) then
          aux_vt_vistos(aux_ds_nome) := true;
          if not aux_vt_ctx.exists(aux_ds_nome) then
            raise_application_error(-20102,
              'Variável :' || aux_ds_nome || ' não existe no contexto (SQL mãe, SQL dos grupos ancestrais ou parâmetros).');
          end if;
          if aux_vt_ctx(aux_ds_nome).tp = 'N' then
            dbms_sql.bind_variable(prm_cursor, aux_ds_nome, aux_vt_ctx(aux_ds_nome).nr);
          elsif aux_vt_ctx(aux_ds_nome).tp = 'D' then
            dbms_sql.bind_variable(prm_cursor, aux_ds_nome, aux_vt_ctx(aux_ds_nome).dt);
          else
            dbms_sql.bind_variable(prm_cursor, aux_ds_nome, aux_vt_ctx(aux_ds_nome).vc);
          end if;
        end if;
      end loop;
    end p_vincula;

  procedure p_abrir_cursor(prm_ds_sql  in  clob, 
                           prm_cursor  out integer, 
                           prm_vt_cols out typ_vt_colunas)
    is
      v_sql  varchar2(32767) := f_limpa_sql(prm_ds_sql);
      v_desc dbms_sql.desc_tab;
      v_n    integer;
      v_nr   number;
      v_dt   date;
      v_vc   varchar2(4000);
      v_ret  integer;
    begin
      prm_cursor := dbms_sql.open_cursor;
      begin
        dbms_sql.parse(prm_cursor, v_sql, dbms_sql.native);
        p_vincula(prm_cursor, v_sql);
        dbms_sql.describe_columns(prm_cursor, v_n, v_desc);
        for i in 1 .. v_n loop
          prm_vt_cols(i).nome := upper(v_desc(i).col_name);
          if v_desc(i).col_type in (2, 100, 101) then            -- NUMBER, BINARY_FLOAT/DOUBLE
            prm_vt_cols(i).tp := 'N';
            dbms_sql.define_column(prm_cursor, i, v_nr);
          elsif v_desc(i).col_type in (12, 180, 181, 231) then   -- DATE e TIMESTAMPs (lidos como DATE)
            prm_vt_cols(i).tp := 'D';
            dbms_sql.define_column(prm_cursor, i, v_dt);
          else                                                   -- demais: texto
            prm_vt_cols(i).tp := 'V';
            dbms_sql.define_column(prm_cursor, i, v_vc, 4000);
          end if;
        end loop;
        v_ret := dbms_sql.execute(prm_cursor);
      exception
        when others then
          if dbms_sql.is_open(prm_cursor) then
            dbms_sql.close_cursor(prm_cursor);
          end if;
          raise;
      end;
    end p_abrir_cursor;

  function le_coluna(p_c in integer, p_cols in typ_vt_colunas, p_i in pls_integer) return typ_rc_valor is
    v typ_rc_valor;
  begin
    v.tp := p_cols(p_i).tp;
    if v.tp = 'N' then
      dbms_sql.column_value(p_c, p_i, v.nr);
    elsif v.tp = 'D' then
      dbms_sql.column_value(p_c, p_i, v.dt);
    else
      dbms_sql.column_value(p_c, p_i, v.vc);
    end if;
    return v;
  end le_coluna;

  procedure carrega_linha(p_c in integer, p_cols in typ_vt_colunas) is
  begin
    for i in 1 .. p_cols.count loop
      aux_vt_ctx(p_cols(i).nome) := le_coluna(p_c, p_cols, i);
    end loop;
  end carrega_linha;

  -- 1ª coluna da 1ª linha (valor nulo se a consulta não retornar linhas)
  function executa_escalar(p_sql in clob) return typ_rc_valor is
    v_c    integer;
    v_cols typ_vt_colunas;
    v      typ_rc_valor;
  begin
    p_abrir_cursor(p_sql, v_c, v_cols);
    if dbms_sql.fetch_rows(v_c) > 0 then
      v := le_coluna(v_c, v_cols, 1);
    end if;
    dbms_sql.close_cursor(v_c);
    return v;
  exception
    when others then
      if v_c is not null and dbms_sql.is_open(v_c) then
        dbms_sql.close_cursor(v_c);
      end if;
      raise;
  end executa_escalar;

  function avaliar_condicao(p_cond in varchar2) return boolean is
    v typ_rc_valor;
  begin
    if trim(p_cond) is null then
      return true;
    end if;
    v := executa_escalar('select 1 from dual where (' || p_cond || ')');
    return not f_nulo(v);
  end avaliar_condicao;

  procedure executa_bloco(p_bloco in varchar2) is
    v_c   integer;
    v_sql varchar2(32767);
    v_ret integer;
  begin
    v_sql := 'begin ' || rtrim(trim(p_bloco), '; ') || '; end;';
    v_c := dbms_sql.open_cursor;
    begin
      dbms_sql.parse(v_c, v_sql, dbms_sql.native);
      p_vincula(v_c, v_sql);
      v_ret := dbms_sql.execute(v_c);
      dbms_sql.close_cursor(v_c);
    exception
      when others then
        if dbms_sql.is_open(v_c) then
          dbms_sql.close_cursor(v_c);
        end if;
        raise;
    end;
  end executa_bloco;

  -- ===================================================================
  -- valor e formatação dos itens
  -- ===================================================================
  function formatar(p_v in typ_rc_valor, p_it in xml_grupo_item%rowtype) return varchar2 is
    v_tp  varchar2(1) := p_v.tp;
    v_nr  number      := p_v.nr;
    v_txt varchar2(32767);
  begin
    if f_nulo(p_v) then
      return null;
    end if;

    -- compatibilidade entre o tipo da origem e dm_tipo_dado
    if p_it.dm_tipo_dado = 'NUM' then
      if v_tp = 'V' then
        begin
          v_nr := to_number(trim(p_v.vc), '99999999999999999999D999999999999', cns_nls_num);
          v_tp := 'N';
        exception
          when others then
            raise_application_error(-20113, 'Item ' || p_it.cd_item || ' (' || p_it.ds_tag ||
              '): valor "' || p_v.vc || '" não é numérico.');
        end;
      elsif v_tp = 'D' then
        raise_application_error(-20114, 'Item ' || p_it.cd_item || ' (' || p_it.ds_tag ||
          '): origem é data, mas dm_tipo_dado = NUM.');
      end if;
    elsif p_it.dm_tipo_dado in ('DAT', 'DTH', 'HOR') and v_tp <> 'D' then
      raise_application_error(-20115, 'Item ' || p_it.cd_item || ' (' || p_it.ds_tag ||
        '): dm_tipo_dado ' || p_it.dm_tipo_dado || ' exige origem DATE/TIMESTAMP.');
    end if;

    if v_tp = 'N' then
      if p_it.nr_decimais is null then
        v_txt := replace(to_char(v_nr, 'TM9', cns_nls_num), ',', '.');
        if substr(v_txt, 1, 1) = '.' then
          v_txt := '0' || v_txt;
        elsif substr(v_txt, 1, 2) = '-.' then
          v_txt := '-0' || substr(v_txt, 2);
        end if;
      else
        v_txt := to_char(round(v_nr, p_it.nr_decimais),
                         'FM99999999999999990' ||
                         case when p_it.nr_decimais > 0
                              then 'D' || rpad('0', p_it.nr_decimais, '0') end,
                         cns_nls_num);
      end if;

    elsif v_tp = 'D' then
      v_txt := case p_it.dm_tipo_dado
                 when 'HOR' then to_char(p_v.dt, 'HH24:MI:SS')
                 when 'DTH' then to_char(p_v.dt, 'YYYY-MM-DD"T"HH24:MI:SS') || aux_ds_fuso
                 else to_char(p_v.dt, 'YYYY-MM-DD')
               end;

    else -- texto
      v_txt := regexp_replace(p_v.vc, '[[:cntrl:]]', ' ');
      if p_it.dm_remove_acentos = 'S' then
        v_txt := convert(v_txt, 'US7ASCII');
      end if;
      if p_it.dm_somente_numeros = 'S' then
        v_txt := regexp_replace(v_txt, '[^0-9]', '');
      end if;
      v_txt := trim(regexp_replace(v_txt, ' {2,}', ' '));
      if p_it.nr_tam_max is not null then
        v_txt := rtrim(substr(v_txt, 1, p_it.nr_tam_max));
      end if;
    end if;

    if p_it.nr_tam_min is not null and v_txt is not null
       and length(v_txt) < p_it.nr_tam_min then
      v_txt := lpad(v_txt, p_it.nr_tam_min, '0');
    end if;

    return v_txt;
  end formatar;

  function valor_item(p_it in xml_grupo_item%rowtype) return varchar2 is
    v     typ_rc_valor;
    v_nome varchar2(128);
    v_txt varchar2(32767);
  begin
    if p_it.dm_origem = 'FIX' then
      v.tp := 'V';
      v.vc := p_it.ds_fonte;
    elsif p_it.dm_origem = 'COL' then
      v_nome := upper(trim(p_it.ds_fonte));
      if not aux_vt_ctx.exists(v_nome) then
        raise_application_error(-20111, 'Item ' || p_it.cd_item || ' (' || p_it.ds_tag ||
          '): coluna ' || v_nome || ' não existe no contexto do grupo atual ou dos ancestrais.');
      end if;
      v := aux_vt_ctx(v_nome);
    else
      v := executa_escalar(p_it.ds_sql);
    end if;

    v_txt := formatar(v, p_it);
    if v_txt is null then
      v_txt := p_it.ds_valor_padrao;
    end if;
    if v_txt is null and p_it.dm_obrigatorio = 'S' then
      raise_application_error(-20112, 'Item ' || p_it.cd_item || ' (' || p_it.ds_tag ||
        '): valor obrigatório está nulo.');
    end if;
    return v_txt;
  end valor_item;

  -- ===================================================================
  -- geração da árvore
  -- ===================================================================
  function gerar_grupo(p_cd_grupo in number, p_nivel in pls_integer) return clob;

  -- um elemento do grupo (linha corrente já carregada no contexto)
  function gerar_elemento(p_g in xml_grupo%rowtype, p_nivel in pls_integer) return clob is
    v_el    clob;
    v_corpo clob;
    v_sub   clob;
    v_attr  varchar2(32767);
    v_it    xml_grupo_item%rowtype;
    v_txt   varchar2(32767);
  begin
    dbms_lob.createtemporary(v_el, true);
    dbms_lob.createtemporary(v_corpo, true);

    -- atributos do próprio elemento
    for a in (select cd_item
                from xml_grupo_item
               where cd_grupo = p_g.cd_grupo
                 and dm_atributo = 'S'
               order by nr_ordem) loop
      select * into v_it from xml_grupo_item where cd_item = a.cd_item;
      if avaliar_condicao(v_it.ds_condicao) then
        v_txt := valor_item(v_it);
        if v_txt is not null then
          v_attr := v_attr || ' ' || v_it.ds_tag || '="' || f_esc(v_txt, true) || '"';
        end if;
      end if;
    end loop;

    -- itens e subgrupos, intercalados por nr_ordem
    for f in (select 'I' tp, cd_item cd, nr_ordem
                from xml_grupo_item
               where cd_grupo = p_g.cd_grupo
                 and dm_atributo = 'N'
              union all
              select 'G', cd_grupo, nr_ordem
                from xml_grupo
               where cd_grupo_pai = p_g.cd_grupo
              order by nr_ordem, tp) loop
      if f.tp = 'I' then
        select * into v_it from xml_grupo_item where cd_item = f.cd;
        if avaliar_condicao(v_it.ds_condicao) then
          v_txt := valor_item(v_it);
          if v_txt is not null then
            p_add_txt(v_corpo, f_ident(p_nivel + 1) || '<' || v_it.ds_tag || '>' ||
                             f_esc(v_txt) || '</' || v_it.ds_tag || '>');
          end if;
        end if;
      else
        v_sub := gerar_grupo(f.cd, p_nivel + 1);
        p_add_clob(v_corpo, v_sub);
        p_libera(v_sub);
      end if;
    end loop;

    if dbms_lob.getlength(v_corpo) = 0 then
      if p_g.dm_gera_vazio = 'S' then
        p_add_txt(v_el, '<' || p_g.ds_tag || v_attr || '/>');
      end if;
    else
      p_add_txt(v_el, '<' || p_g.ds_tag || v_attr || '>');
      p_add_clob(v_el, v_corpo);
      p_add_txt(v_el, f_ident(p_nivel) || '</' || p_g.ds_tag || '>');
    end if;

    p_libera(v_corpo);
    return v_el;
  end gerar_elemento;

  -- todas as ocorrências do grupo (uma por linha do SQL quando dm_repetir = 'S')
  function gerar_grupo(p_cd_grupo in number, p_nivel in pls_integer) return clob is
    v_g       xml_grupo%rowtype;
    v_out     clob;
    v_el      clob;
    v_ctx_in  typ_vt_ctx := aux_vt_ctx;      -- contexto herdado do pai
    v_c       integer;
    v_cols    typ_vt_colunas;
    v_linha   pls_integer := 0;
    v_aux     typ_rc_valor;
    v_tem_sql boolean;
  begin
    select * into v_g from xml_grupo where cd_grupo = p_cd_grupo;
    dbms_lob.createtemporary(v_out, true);

    v_tem_sql := v_g.ds_sql is not null;
    if v_tem_sql then
      p_abrir_cursor(v_g.ds_sql, v_c, v_cols);
    end if;

    loop
      if v_tem_sql then
        exit when dbms_sql.fetch_rows(v_c) = 0;
      elsif v_linha = 1 then
        exit;                       -- sem SQL: o grupo sai uma única vez
      end if;
      v_linha := v_linha + 1;

      aux_vt_ctx := v_ctx_in;            -- cada linha parte do contexto do pai
      if v_tem_sql then
        carrega_linha(v_c, v_cols);
      end if;
      v_aux := null;
      v_aux.tp := 'N';
      v_aux.nr := v_linha;
      aux_vt_ctx('XML_NR_LINHA') := v_aux;

      if avaliar_condicao(v_g.ds_condicao) then
        v_el := gerar_elemento(v_g, p_nivel);
        if dbms_lob.getlength(v_el) > 0 then
          if p_nivel > 0 then
            p_add_txt(v_out, f_ident(p_nivel));
          end if;
          p_add_clob(v_out, v_el);
        end if;
        p_libera(v_el);
      end if;

      exit when v_tem_sql and v_g.dm_repetir = 'N';
    end loop;

    aux_vt_ctx := v_ctx_in;
    if v_tem_sql then
      dbms_sql.close_cursor(v_c);
    end if;
    return v_out;
  exception
    when others then
      if v_c is not null and dbms_sql.is_open(v_c) then
        dbms_sql.close_cursor(v_c);
      end if;
      raise;
  end gerar_grupo;

  -- ===================================================================
  -- API pública
  -- ===================================================================
  function f_gerar_xml(prm_cd_layout     in number,
                       prm_vt_parametros in typ_vt_parametros) 
    return clob 
    is
      v_l     xml_layout%rowtype;
      v_nome  varchar2(128);
      v_v     typ_rc_valor;
      v_c     integer;
      v_cols  typ_vt_colunas;
      v_n     number;
      v_raiz  number;
      v_xml   clob;
      v_corpo clob;
    begin
      begin
        select * into v_l from xml_layout where cd_layout = prm_cd_layout;
      exception
        when no_data_found then
          raise_application_error(-20120, 'Layout ' || prm_cd_layout || ' não cadastrado.');
      end;

      aux_vt_ctx.delete;
      aux_bl_indentar := (v_l.dm_indentar = 'S');
      aux_ds_fuso     := v_l.ds_fuso_horario;

      -- parâmetros -> contexto
      v_nome := prm_vt_parametros.first;
      while v_nome is not null loop
        v_v := null;
        v_v.tp := 'V';
        v_v.vc := prm_vt_parametros(v_nome);
        aux_vt_ctx(upper(v_nome)) := v_v;
        v_nome := prm_vt_parametros.next(v_nome);
      end loop;

      if v_l.ds_procedure is not null then
        executa_bloco(v_l.ds_procedure);
      end if;

      -- SQL mãe: a 1ª linha entra no contexto
      if v_l.ds_sql is not null then
        p_abrir_cursor(v_l.ds_sql, v_c, v_cols);
        if dbms_sql.fetch_rows(v_c) = 0 then
          dbms_sql.close_cursor(v_c);
          raise_application_error(-20121, 'O SQL mãe do layout ' || prm_cd_layout ||
            ' não retornou registros.');
        end if;
        carrega_linha(v_c, v_cols);
        dbms_sql.close_cursor(v_c);
      end if;

      select count(*) into v_n
        from xml_grupo
       where cd_layout = prm_cd_layout and cd_grupo_pai is null;
      if v_n <> 1 then
        raise_application_error(-20122, 'O layout ' || prm_cd_layout ||
          ' precisa de exatamente um grupo raiz (cd_grupo_pai nulo).');
      end if;
      select cd_grupo into v_raiz
        from xml_grupo
       where cd_layout = prm_cd_layout and cd_grupo_pai is null;

      dbms_lob.createtemporary(v_xml, true);
      if v_l.dm_declaracao = 'S' then
        p_add_txt(v_xml, '<?xml version="1.0" encoding="' || v_l.ds_encoding || '"?>' ||
                       case when aux_bl_indentar then chr(10) end);
      end if;

      v_corpo := gerar_grupo(v_raiz, 0);
      if dbms_lob.getlength(v_corpo) = 0 then
        p_libera(v_corpo);
        raise_application_error(-20123, 'O elemento raiz do layout ' || prm_cd_layout ||
          ' não gerou conteúdo (verifique ds_condicao e os itens).');
      end if;
      p_add_clob(v_xml, v_corpo);
      p_libera(v_corpo);

      return v_xml;
    end f_gerar_xml;

  function f_gerar_xml(prm_cd_layout in number,
                       prm_ds_nome   in varchar2,
                       prm_ds_valor  in varchar2) 
    return clob 
    is
      aux_vt_params typ_vt_parametros;
    begin
      aux_vt_params(prm_ds_nome) := prm_ds_valor;
      return f_gerar_xml(prm_cd_layout, aux_vt_params);
    end f_gerar_xml;

  function f_gerar_xml(prm_cd_layout in number) 
    return clob 
    is
      aux_vt_params typ_vt_parametros;
    begin
      return f_gerar_xml(prm_cd_layout, aux_vt_params);
    end f_gerar_xml;

  function f_dv_nfe(prm_ds_chave in varchar2) 
    return varchar2 
    is
      aux_nr_soma number      := 0;
      aux_nr_peso pls_integer := 2;
    begin
      for i in reverse 1 .. length(prm_ds_chave) loop
        aux_nr_soma := aux_nr_soma + to_number(substr(prm_ds_chave, i, 1)) * aux_nr_peso;
        aux_nr_peso := case when aux_nr_peso = 9 then 2 else aux_nr_peso + 1 end;
      end loop;
      aux_nr_soma := mod(aux_nr_soma, 11);
      return to_char(case when aux_nr_soma in (0, 1) then 0 else 11 - aux_nr_soma end);
    end f_dv_nfe;

end k_xml_gerador;
/
