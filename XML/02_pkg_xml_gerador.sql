

-- =====================================================================
-- PKG_XML_GERADOR
-- Gera o corpo de um XML (CLOB) a partir do layout cadastrado em
-- xml_layout / xml_grupo / xml_grupo_item. A assinatura é feita fora.
--
-- Regras principais:
--  * Existe um único grupo raiz por layout (cd_grupo_pai nulo).
--  * Contexto: colunas do SQL mãe e dos SQLs dos grupos (da raiz até o
--    grupo atual) ficam disponíveis como binds :NOME_DA_COLUNA, tanto nos
--    SQLs filhos quanto nos itens (COL, SQL) e nas condições.
--    Parâmetros passados em gerar_xml também entram no contexto.
--    :XML_NR_LINHA = número (1..n) da linha corrente do grupo.
--  * Itens e subgrupos do mesmo pai são ordenados juntos por nr_ordem.
--  * Item nulo: omite a tag (dm_obrigatorio = 'N') ou gera erro ('S').
--  * Grupo sem conteúdo é omitido (a não ser que dm_gera_vazio = 'S').
--  * Limites: SQLs com até 32767 caracteres; não usar ':letra' dentro de
--    literais; o pacote guarda estado de sessão (não é reentrante).
-- =====================================================================

create or replace package pkg_xml_gerador as

  type t_parametros is table of varchar2(4000) index by varchar2(128);

  -- gera o XML do layout com os parâmetros informados (nome => valor)
  function gerar_xml(p_cd_layout in number,
                     p_parametros in t_parametros) return clob;

  -- atalho com um único parâmetro
  function gerar_xml(p_cd_layout in number,
                     p_nome      in varchar2,
                     p_valor     in varchar2) return clob;

  -- atalho sem parâmetros
  function gerar_xml(p_cd_layout in number) return clob;

  -- dígito verificador (módulo 11) dos 43 primeiros dígitos da chave da NF-e
  function dv_nfe(p_chave in varchar2) return varchar2;

end pkg_xml_gerador;
/
create or replace package body pkg_xml_gerador as

  c_max_sql constant pls_integer  := 32767;
  c_nls_num constant varchar2(40) := 'NLS_NUMERIC_CHARACTERS=''.,''';

  -- valor tipado do contexto: N = número, D = data, V = texto
  type t_valor is record (
    tp varchar2(1),
    vc varchar2(4000),
    nr number,
    dt date
  );
  type t_ctx is table of t_valor index by varchar2(128);

  type t_coluna is record (nome varchar2(128), tp varchar2(1));
  type t_colunas is table of t_coluna index by pls_integer;

  type t_nomes is table of boolean index by varchar2(128);

  g_ctx      t_ctx;
  g_indentar boolean       := false;
  g_fuso     varchar2(10)  := '-03:00';

  -- ===================================================================
  -- utilitários de texto / LOB
  -- ===================================================================
  function nulo(p_v in t_valor) return boolean is
  begin
    if p_v.tp = 'N' then
      return p_v.nr is null;
    elsif p_v.tp = 'D' then
      return p_v.dt is null;
    end if;
    return p_v.vc is null;
  end nulo;

  function ident(p_nivel in pls_integer) return varchar2 is
  begin
    if g_indentar then
      return chr(10) || rpad(' ', 2 * p_nivel, ' ');
    end if;
    return null;
  end ident;

  function esc(p_txt in varchar2, p_atributo in boolean default false) return varchar2 is
    v varchar2(32767) := p_txt;
  begin
    v := replace(v, '&', '&amp;');
    v := replace(v, '<', '&lt;');
    v := replace(v, '>', '&gt;');
    if p_atributo then
      v := replace(v, '"', '&quot;');
    end if;
    return v;
  end esc;

  procedure add_txt(p_dest in out nocopy clob, p_txt in varchar2) is
  begin
    if p_txt is not null then
      dbms_lob.writeappend(p_dest, length(p_txt), p_txt);
    end if;
  end add_txt;

  procedure add_clob(p_dest in out nocopy clob, p_src in clob) is
  begin
    if p_src is not null and dbms_lob.getlength(p_src) > 0 then
      dbms_lob.append(p_dest, p_src);
    end if;
  end add_clob;

  procedure libera(p_lob in out nocopy clob) is
  begin
    if p_lob is not null and dbms_lob.istemporary(p_lob) = 1 then
      dbms_lob.freetemporary(p_lob);
    end if;
  end libera;

  function limpa_sql(p_sql in clob) return varchar2 is
    v varchar2(32767);
  begin
    if p_sql is null then
      return null;
    end if;
    if dbms_lob.getlength(p_sql) > c_max_sql then
      raise_application_error(-20100, 'SQL excede ' || c_max_sql || ' caracteres.');
    end if;
    v := dbms_lob.substr(p_sql, c_max_sql, 1);
    return regexp_replace(v, '[;/[:space:]]+$', '');
  end limpa_sql;

  -- ===================================================================
  -- execução dinâmica (DBMS_SQL) com binds vindos do contexto
  -- ===================================================================
  procedure vincula(p_c in integer, p_sql in varchar2) is
    v_i     pls_integer := 0;
    v_nome  varchar2(128);
    v_vistos t_nomes;
  begin
    loop
      v_i := v_i + 1;
      v_nome := regexp_substr(p_sql, ':([A-Za-z][A-Za-z0-9_$#]*)', 1, v_i, null, 1);
      exit when v_nome is null;
      v_nome := upper(v_nome);
      if not v_vistos.exists(v_nome) then
        v_vistos(v_nome) := true;
        if not g_ctx.exists(v_nome) then
          raise_application_error(-20102,
            'Variável :' || v_nome || ' não existe no contexto (SQL mãe, SQL dos grupos ancestrais ou parâmetros).');
        end if;
        if g_ctx(v_nome).tp = 'N' then
          dbms_sql.bind_variable(p_c, v_nome, g_ctx(v_nome).nr);
        elsif g_ctx(v_nome).tp = 'D' then
          dbms_sql.bind_variable(p_c, v_nome, g_ctx(v_nome).dt);
        else
          dbms_sql.bind_variable(p_c, v_nome, g_ctx(v_nome).vc);
        end if;
      end if;
    end loop;
  end vincula;

  procedure abrir(p_sql in clob, o_c out integer, o_cols out t_colunas) is
    v_sql  varchar2(32767) := limpa_sql(p_sql);
    v_desc dbms_sql.desc_tab;
    v_n    integer;
    v_nr   number;
    v_dt   date;
    v_vc   varchar2(4000);
    v_ret  integer;
  begin
    o_c := dbms_sql.open_cursor;
    begin
      dbms_sql.parse(o_c, v_sql, dbms_sql.native);
      vincula(o_c, v_sql);
      dbms_sql.describe_columns(o_c, v_n, v_desc);
      for i in 1 .. v_n loop
        o_cols(i).nome := upper(v_desc(i).col_name);
        if v_desc(i).col_type in (2, 100, 101) then            -- NUMBER, BINARY_FLOAT/DOUBLE
          o_cols(i).tp := 'N';
          dbms_sql.define_column(o_c, i, v_nr);
        elsif v_desc(i).col_type in (12, 180, 181, 231) then   -- DATE e TIMESTAMPs (lidos como DATE)
          o_cols(i).tp := 'D';
          dbms_sql.define_column(o_c, i, v_dt);
        else                                                   -- demais: texto
          o_cols(i).tp := 'V';
          dbms_sql.define_column(o_c, i, v_vc, 4000);
        end if;
      end loop;
      v_ret := dbms_sql.execute(o_c);
    exception
      when others then
        if dbms_sql.is_open(o_c) then
          dbms_sql.close_cursor(o_c);
        end if;
        raise;
    end;
  end abrir;

  function le_coluna(p_c in integer, p_cols in t_colunas, p_i in pls_integer) return t_valor is
    v t_valor;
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

  procedure carrega_linha(p_c in integer, p_cols in t_colunas) is
  begin
    for i in 1 .. p_cols.count loop
      g_ctx(p_cols(i).nome) := le_coluna(p_c, p_cols, i);
    end loop;
  end carrega_linha;

  -- 1ª coluna da 1ª linha (valor nulo se a consulta não retornar linhas)
  function executa_escalar(p_sql in clob) return t_valor is
    v_c    integer;
    v_cols t_colunas;
    v      t_valor;
  begin
    abrir(p_sql, v_c, v_cols);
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
    v t_valor;
  begin
    if trim(p_cond) is null then
      return true;
    end if;
    v := executa_escalar('select 1 from dual where (' || p_cond || ')');
    return not nulo(v);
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
      vincula(v_c, v_sql);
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
  function formatar(p_v in t_valor, p_it in xml_grupo_item%rowtype) return varchar2 is
    v_tp  varchar2(1) := p_v.tp;
    v_nr  number      := p_v.nr;
    v_txt varchar2(32767);
  begin
    if nulo(p_v) then
      return null;
    end if;

    -- compatibilidade entre o tipo da origem e dm_tipo_dado
    if p_it.dm_tipo_dado = 'NUM' then
      if v_tp = 'V' then
        begin
          v_nr := to_number(trim(p_v.vc), '99999999999999999999D999999999999', c_nls_num);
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
        v_txt := replace(to_char(v_nr, 'TM9', c_nls_num), ',', '.');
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
                         c_nls_num);
      end if;

    elsif v_tp = 'D' then
      v_txt := case p_it.dm_tipo_dado
                 when 'HOR' then to_char(p_v.dt, 'HH24:MI:SS')
                 when 'DTH' then to_char(p_v.dt, 'YYYY-MM-DD"T"HH24:MI:SS') || g_fuso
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
    v     t_valor;
    v_nome varchar2(128);
    v_txt varchar2(32767);
  begin
    if p_it.dm_origem = 'FIX' then
      v.tp := 'V';
      v.vc := p_it.ds_fonte;
    elsif p_it.dm_origem = 'COL' then
      v_nome := upper(trim(p_it.ds_fonte));
      if not g_ctx.exists(v_nome) then
        raise_application_error(-20111, 'Item ' || p_it.cd_item || ' (' || p_it.ds_tag ||
          '): coluna ' || v_nome || ' não existe no contexto do grupo atual ou dos ancestrais.');
      end if;
      v := g_ctx(v_nome);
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
          v_attr := v_attr || ' ' || v_it.ds_tag || '="' || esc(v_txt, true) || '"';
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
            add_txt(v_corpo, ident(p_nivel + 1) || '<' || v_it.ds_tag || '>' ||
                             esc(v_txt) || '</' || v_it.ds_tag || '>');
          end if;
        end if;
      else
        v_sub := gerar_grupo(f.cd, p_nivel + 1);
        add_clob(v_corpo, v_sub);
        libera(v_sub);
      end if;
    end loop;

    if dbms_lob.getlength(v_corpo) = 0 then
      if p_g.dm_gera_vazio = 'S' then
        add_txt(v_el, '<' || p_g.ds_tag || v_attr || '/>');
      end if;
    else
      add_txt(v_el, '<' || p_g.ds_tag || v_attr || '>');
      add_clob(v_el, v_corpo);
      add_txt(v_el, ident(p_nivel) || '</' || p_g.ds_tag || '>');
    end if;

    libera(v_corpo);
    return v_el;
  end gerar_elemento;

  -- todas as ocorrências do grupo (uma por linha do SQL quando dm_repetir = 'S')
  function gerar_grupo(p_cd_grupo in number, p_nivel in pls_integer) return clob is
    v_g       xml_grupo%rowtype;
    v_out     clob;
    v_el      clob;
    v_ctx_in  t_ctx := g_ctx;      -- contexto herdado do pai
    v_c       integer;
    v_cols    t_colunas;
    v_linha   pls_integer := 0;
    v_aux     t_valor;
    v_tem_sql boolean;
  begin
    select * into v_g from xml_grupo where cd_grupo = p_cd_grupo;
    dbms_lob.createtemporary(v_out, true);

    v_tem_sql := v_g.ds_sql is not null;
    if v_tem_sql then
      abrir(v_g.ds_sql, v_c, v_cols);
    end if;

    loop
      if v_tem_sql then
        exit when dbms_sql.fetch_rows(v_c) = 0;
      elsif v_linha = 1 then
        exit;                       -- sem SQL: o grupo sai uma única vez
      end if;
      v_linha := v_linha + 1;

      g_ctx := v_ctx_in;            -- cada linha parte do contexto do pai
      if v_tem_sql then
        carrega_linha(v_c, v_cols);
      end if;
      v_aux := null;
      v_aux.tp := 'N';
      v_aux.nr := v_linha;
      g_ctx('XML_NR_LINHA') := v_aux;

      if avaliar_condicao(v_g.ds_condicao) then
        v_el := gerar_elemento(v_g, p_nivel);
        if dbms_lob.getlength(v_el) > 0 then
          if p_nivel > 0 then
            add_txt(v_out, ident(p_nivel));
          end if;
          add_clob(v_out, v_el);
        end if;
        libera(v_el);
      end if;

      exit when v_tem_sql and v_g.dm_repetir = 'N';
    end loop;

    g_ctx := v_ctx_in;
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
  function gerar_xml(p_cd_layout in number,
                     p_parametros in t_parametros) return clob is
    v_l     xml_layout%rowtype;
    v_nome  varchar2(128);
    v_v     t_valor;
    v_c     integer;
    v_cols  t_colunas;
    v_n     number;
    v_raiz  number;
    v_xml   clob;
    v_corpo clob;
  begin
    begin
      select * into v_l from xml_layout where cd_layout = p_cd_layout;
    exception
      when no_data_found then
        raise_application_error(-20120, 'Layout ' || p_cd_layout || ' não cadastrado.');
    end;

    g_ctx.delete;
    g_indentar := (v_l.dm_indentar = 'S');
    g_fuso     := v_l.ds_fuso_horario;

    -- parâmetros -> contexto
    v_nome := p_parametros.first;
    while v_nome is not null loop
      v_v := null;
      v_v.tp := 'V';
      v_v.vc := p_parametros(v_nome);
      g_ctx(upper(v_nome)) := v_v;
      v_nome := p_parametros.next(v_nome);
    end loop;

    if v_l.ds_procedure is not null then
      executa_bloco(v_l.ds_procedure);
    end if;

    -- SQL mãe: a 1ª linha entra no contexto
    if v_l.ds_sql is not null then
      abrir(v_l.ds_sql, v_c, v_cols);
      if dbms_sql.fetch_rows(v_c) = 0 then
        dbms_sql.close_cursor(v_c);
        raise_application_error(-20121, 'O SQL mãe do layout ' || p_cd_layout ||
          ' não retornou registros.');
      end if;
      carrega_linha(v_c, v_cols);
      dbms_sql.close_cursor(v_c);
    end if;

    select count(*) into v_n
      from xml_grupo
     where cd_layout = p_cd_layout and cd_grupo_pai is null;
    if v_n <> 1 then
      raise_application_error(-20122, 'O layout ' || p_cd_layout ||
        ' precisa de exatamente um grupo raiz (cd_grupo_pai nulo).');
    end if;
    select cd_grupo into v_raiz
      from xml_grupo
     where cd_layout = p_cd_layout and cd_grupo_pai is null;

    dbms_lob.createtemporary(v_xml, true);
    if v_l.dm_declaracao = 'S' then
      add_txt(v_xml, '<?xml version="1.0" encoding="' || v_l.ds_encoding || '"?>' ||
                     case when g_indentar then chr(10) end);
    end if;

    v_corpo := gerar_grupo(v_raiz, 0);
    if dbms_lob.getlength(v_corpo) = 0 then
      libera(v_corpo);
      raise_application_error(-20123, 'O elemento raiz do layout ' || p_cd_layout ||
        ' não gerou conteúdo (verifique ds_condicao e os itens).');
    end if;
    add_clob(v_xml, v_corpo);
    libera(v_corpo);

    return v_xml;
  end gerar_xml;

  function gerar_xml(p_cd_layout in number,
                     p_nome      in varchar2,
                     p_valor     in varchar2) return clob is
    v_p t_parametros;
  begin
    v_p(p_nome) := p_valor;
    return gerar_xml(p_cd_layout, v_p);
  end gerar_xml;

  function gerar_xml(p_cd_layout in number) return clob is
    v_p t_parametros;
  begin
    return gerar_xml(p_cd_layout, v_p);
  end gerar_xml;

  function dv_nfe(p_chave in varchar2) return varchar2 is
    v_soma number      := 0;
    v_peso pls_integer := 2;
  begin
    for i in reverse 1 .. length(p_chave) loop
      v_soma := v_soma + to_number(substr(p_chave, i, 1)) * v_peso;
      v_peso := case when v_peso = 9 then 2 else v_peso + 1 end;
    end loop;
    v_soma := mod(v_soma, 11);
    return to_char(case when v_soma in (0, 1) then 0 else 11 - v_soma end);
  end dv_nfe;

end pkg_xml_gerador;
/
