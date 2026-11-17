CREATE OR REPLACE PACKAGE k_gerador_pdf AS
  /*
    Gerador dinâmico de relatórios em PDF (PL_FPDF), com o layout cadastrado em
    relatorio, relatorio_secao e relatorio_secao_campo.

    Uso por processo:
      DECLARE v_arq VARCHAR2(200);
      BEGIN
        k_gerador_pdf.p_gerar_relatorio_prcsso(1234, v_arq);   -- grava no diretório do processo
      END;

    Uso direto (devolve o PDF; parâmetros nomeados como no cadastro):
      v_param('P_DT_INI') := '01/10/2026';
      v_pdf := k_gerador_pdf.f_gera_relatorio(10, v_param);
  */

  FUNCTION f_gera_relatorio(PRM_CD_relatorio IN relatorio.cd_relatorio%TYPE,
                            PRM_VT_param     IN k_gerador_pdf_util.TYP_VT_valor) RETURN BLOB;

  PROCEDURE p_gerar_relatorio_prcsso(PRM_CD_processo IN  NUMBER,
                                     PRM_DS_arquivo  OUT VARCHAR2);

  FUNCTION f_gerar_relatorio_prcsso(PRM_CD_processo IN NUMBER) RETURN VARCHAR2;
END k_gerador_pdf;
/
create or replace package body k_gerador_pdf as

  cns_nr_alt_padrao constant number := 6;     -- altura de seção sem nr_altura (mm)
  cns_nr_margem_pad constant number := 10;    -- margem sem cadastro (mm)

  type typ_vt_campo is table of relatorio_secao_campo%rowtype index by pls_integer;

  -- seção que se repete em toda página (cabeçalho ou rodapé de 1º nível)
  type rc_repet is record (rc_secao  relatorio_secao%rowtype,
                           vt_campo  typ_vt_campo,
                           rc_ctx    k_gerador_pdf_util.rc_contexto,
                           nr_altura number);
  type typ_vt_repet is table of rc_repet index by pls_integer;

  -- estado do documento em geração
  g_rc_relat        relatorio%rowtype;
  g_rc_params       k_gerador_pdf_util.rc_contexto;   -- só os parâmetros do processo
  g_rc_ctx_ult      k_gerador_pdf_util.rc_contexto;   -- contexto do último bloco desenhado (rodapés)
  g_vt_cab          typ_vt_repet;
  g_vt_rod          typ_vt_repet;
  g_nr_larg_pag     number;
  g_nr_alt_pag      number;
  g_nr_x0           number;
  g_nr_larg_util    number;
  g_nr_y            number;
  g_nr_y_max        number;
  g_nr_pagina       pls_integer := 0;
  g_dm_pagina_vazia boolean := true;

  procedure p_processa_secoes(prm_cd_pai in relatorio_secao.cd_secao%type,
                              prm_rc_ctx in k_gerador_pdf_util.rc_contexto);

  ------------------------------------------------------------------------------
  -- seções e campos
  ------------------------------------------------------------------------------
  function f_carrega_campos(prm_cd_secao in relatorio_secao.cd_secao%type) return typ_vt_campo is
    aux_vt_campo typ_vt_campo;
  begin
    select *
      bulk collect into aux_vt_campo
      from relatorio_secao_campo
     where cd_secao = prm_cd_secao
     order by nr_ordem, cd_campo;
    return aux_vt_campo;
  end f_carrega_campos;

  function f_altura_bloco(prm_rc_secao in relatorio_secao%rowtype,
                          prm_vt_campo in typ_vt_campo,
                          prm_rc_ctx   in k_gerador_pdf_util.rc_contexto) return number is
    aux_nr_altura number := nvl(prm_rc_secao.nr_altura, cns_nr_alt_padrao);
  begin
    for i in 1 .. prm_vt_campo.count loop
      aux_nr_altura := greatest(aux_nr_altura,
                                k_gerador_pdf_campo.f_altura_necessaria(prm_vt_campo(i), prm_rc_secao, prm_rc_ctx));
    end loop;
    return aux_nr_altura;
  end f_altura_bloco;

  -- desenha a seção (fundo, bordas e campos) em (margem esquerda, prm_nr_y). não mexe no cursor de página.
  procedure p_desenha_bloco(prm_rc_secao  in relatorio_secao%rowtype,
                            prm_vt_campo  in typ_vt_campo,
                            prm_rc_ctx    in k_gerador_pdf_util.rc_contexto,
                            prm_nr_linha  in pls_integer,
                            prm_nr_altura in number,
                            prm_nr_y      in number) is
    aux_ds_cor relatorio_secao.ds_cor_fundo%type;
  begin
    if nvl(prm_rc_secao.dm_alter_cor_ln, 'N') = 'S' and mod(prm_nr_linha, 2) = 0 then
      aux_ds_cor := prm_rc_secao.ds_cor_alterna;
    else
      aux_ds_cor := prm_rc_secao.ds_cor_fundo;
    end if;

    if aux_ds_cor is not null then
      k_gerador_pdf_util.p_cor_fundo(aux_ds_cor);
      pl_fpdf.rect(g_nr_x0, prm_nr_y, g_nr_larg_util, prm_nr_altura, 'F');
    end if;

    for i in 1 .. prm_vt_campo.count loop
      k_gerador_pdf_campo.p_desenha_campo(prm_vt_campo(i), prm_rc_secao, g_nr_x0, prm_nr_y, prm_nr_altura, prm_rc_ctx);
    end loop;

    k_gerador_pdf_util.p_bordas(g_nr_x0, prm_nr_y, g_nr_larg_util, prm_nr_altura, prm_rc_secao.dm_borda_sup,
                                prm_rc_secao.dm_borda_inf, prm_rc_secao.dm_borda_dir, prm_rc_secao.dm_borda_esq);
  end p_desenha_bloco;

  procedure p_desenha_rotulos(prm_rc_secao  in relatorio_secao%rowtype,
                              prm_vt_campo  in typ_vt_campo,
                              prm_nr_altura in number) is
  begin
    for i in 1 .. prm_vt_campo.count loop
      k_gerador_pdf_campo.p_desenha_rotulo(prm_vt_campo(i), prm_rc_secao, g_nr_x0, g_nr_y, prm_nr_altura);
    end loop;
    g_nr_y := g_nr_y + prm_nr_altura;
    g_dm_pagina_vazia := false;
  end p_desenha_rotulos;

  ------------------------------------------------------------------------------
  -- páginas
  ------------------------------------------------------------------------------
  procedure p_desenha_rodapes is
    aux_nr_total number := 0;
    aux_nr_y     number;
  begin
    for i in 1 .. g_vt_rod.count loop
      aux_nr_total := aux_nr_total + g_vt_rod(i).nr_altura;
    end loop;
    aux_nr_y := g_nr_alt_pag - nvl(g_rc_relat.nr_margem_inf, cns_nr_margem_pad) - aux_nr_total;
    for i in 1 .. g_vt_rod.count loop
      p_desenha_bloco(g_vt_rod(i).rc_secao, g_vt_rod(i).vt_campo, g_rc_ctx_ult, 1, g_vt_rod(i).nr_altura, aux_nr_y);
      aux_nr_y := aux_nr_y + g_vt_rod(i).nr_altura;
    end loop;
  end p_desenha_rodapes;

  procedure p_nova_pagina is
  begin
    if g_nr_pagina > 0 then
      p_desenha_rodapes;
    end if;

    pl_fpdf.addpage;
    g_nr_pagina := g_nr_pagina + 1;

    if g_rc_relat.dm_cor_fundo is not null then
      k_gerador_pdf_util.p_cor_fundo(g_rc_relat.dm_cor_fundo);
      pl_fpdf.rect(0, 0, g_nr_larg_pag, g_nr_alt_pag, 'F');
    end if;

    k_gerador_pdf_util.p_bordas(g_nr_x0, nvl(g_rc_relat.nr_margem_sup, cns_nr_margem_pad), g_nr_larg_util,
                                g_nr_alt_pag - nvl(g_rc_relat.nr_margem_sup, cns_nr_margem_pad)
                                             - nvl(g_rc_relat.nr_margem_inf, cns_nr_margem_pad),
                                g_rc_relat.dm_borda_sup, g_rc_relat.dm_borda_inf,
                                g_rc_relat.dm_borda_dir, g_rc_relat.dm_borda_esq);

    g_nr_y := nvl(g_rc_relat.nr_margem_sup, cns_nr_margem_pad);

    -- cabeçalhos de 1º nível com dm_repetir = 's'
    for i in 1 .. g_vt_cab.count loop
      p_desenha_bloco(g_vt_cab(i).rc_secao, g_vt_cab(i).vt_campo, g_vt_cab(i).rc_ctx, 1, g_vt_cab(i).nr_altura, g_nr_y);
      g_nr_y := g_nr_y + g_vt_cab(i).nr_altura;
    end loop;

    g_dm_pagina_vazia := true;
  end p_nova_pagina;

  -- abre página nova se o bloco não couber (a página vazia aceita qualquer altura, para não entrar em laço)
  procedure p_garante_espaco(prm_nr_altura in number) is
  begin
    if g_nr_y + prm_nr_altura > g_nr_y_max + 0.001 and not g_dm_pagina_vazia then
      p_nova_pagina;
    end if;
  end p_garante_espaco;

  procedure p_registra_repet(prm_vt_repet in out nocopy typ_vt_repet,
                             prm_rc_secao in relatorio_secao%rowtype,
                             prm_vt_campo in typ_vt_campo,
                             prm_rc_ctx   in k_gerador_pdf_util.rc_contexto,
                             prm_nr_altura in number) is
    aux_nr_idx pls_integer := null;
  begin
    for i in 1 .. prm_vt_repet.count loop
      if prm_vt_repet(i).rc_secao.cd_secao = prm_rc_secao.cd_secao then
        aux_nr_idx := i;
        exit;
      end if;
    end loop;
    if aux_nr_idx is null then
      aux_nr_idx := prm_vt_repet.count + 1;
    end if;
    prm_vt_repet(aux_nr_idx).rc_secao  := prm_rc_secao;
    prm_vt_repet(aux_nr_idx).vt_campo  := prm_vt_campo;
    prm_vt_repet(aux_nr_idx).rc_ctx    := prm_rc_ctx;
    prm_vt_repet(aux_nr_idx).nr_altura := prm_nr_altura;
  end p_registra_repet;

  ------------------------------------------------------------------------------
  -- processamento das seções
  ------------------------------------------------------------------------------
  procedure p_processa_secao(prm_rc_secao in relatorio_secao%rowtype,
                             prm_rc_ctx   in k_gerador_pdf_util.rc_contexto) is
    aux_vt_campo     typ_vt_campo;
    aux_rc_cursor    k_gerador_pdf_util.rc_cursor;
    aux_rc_linha     k_gerador_pdf_util.rc_contexto;
    aux_rc_ctx_linha k_gerador_pdf_util.rc_contexto;
    aux_rc_ctx_bind  k_gerador_pdf_util.rc_contexto;
    aux_dm_com_sql   boolean := prm_rc_secao.ds_sql is not null;
    aux_dm_lista     boolean := prm_rc_secao.dm_tipo_secao = 'L';
    aux_nr_linha     pls_integer := 0;
    aux_nr_altura    number;
    aux_nr_alt_rot   number := nvl(prm_rc_secao.nr_altura, cns_nr_alt_padrao);
    aux_nr_pag_rot   pls_integer := -1;          -- página em que o cabeçalho da lista foi desenhado
    aux_nr_extra     number;
  begin
    if prm_rc_secao.dm_tipo_secao not in ('C', 'L', 'D', 'R') then
      raise_application_error(-20911, 'Tipo de seção inválido: ' || prm_rc_secao.dm_tipo_secao
                                      || ' (cd_secao ' || prm_rc_secao.cd_secao || ')');
    end if;

    -- rodapé repetido de 1º nível é desenhado no fim de cada página, não no fluxo
    if prm_rc_secao.cd_secao_pai is null and prm_rc_secao.dm_tipo_secao = 'R'
       and nvl(prm_rc_secao.dm_repetir, 'N') = 'S' then
      return;
    end if;

    if not k_gerador_pdf_util.f_avalia_condicao(prm_rc_secao.ds_condicao, prm_rc_ctx) then
      return;
    end if;

    aux_vt_campo := f_carrega_campos(prm_rc_secao.cd_secao);

    if aux_dm_com_sql then
      if nvl(prm_rc_secao.dm_busca_param_sup, 'N') = 'S' then
        aux_rc_ctx_bind := prm_rc_ctx;          -- parâmetros + colunas do pai
      else
        aux_rc_ctx_bind := g_rc_params;         -- só os parâmetros do processo
      end if;
      k_gerador_pdf_util.p_abre_cursor(prm_rc_secao.ds_sql, aux_rc_ctx_bind, aux_rc_cursor);
    end if;

    loop
      if aux_dm_com_sql then
        exit when not k_gerador_pdf_util.f_busca_linha(aux_rc_cursor, aux_rc_linha);
        aux_rc_ctx_linha := k_gerador_pdf_util.f_mescla_ctx(prm_rc_ctx, aux_rc_linha);
      else
        aux_rc_ctx_linha := prm_rc_ctx;
      end if;
      aux_nr_linha := aux_nr_linha + 1;

      -- dm_quebra: página nova a cada linha (menos se a página ainda está vazia)
      if nvl(prm_rc_secao.dm_quebra, 'N') = 'S' and not g_dm_pagina_vazia then
        p_nova_pagina;
      end if;

      aux_nr_altura := f_altura_bloco(prm_rc_secao, aux_vt_campo, aux_rc_ctx_linha);

      if aux_dm_lista then
        aux_nr_extra := case when aux_nr_pag_rot <> g_nr_pagina then aux_nr_alt_rot else 0 end;
        p_garante_espaco(aux_nr_altura + aux_nr_extra);
        if aux_nr_pag_rot <> g_nr_pagina then     -- 1ª linha, ou página nova: repete os rótulos
          p_desenha_rotulos(prm_rc_secao, aux_vt_campo, aux_nr_alt_rot);
          aux_nr_pag_rot := g_nr_pagina;
        end if;
      else
        p_garante_espaco(aux_nr_altura);
      end if;

      p_desenha_bloco(prm_rc_secao, aux_vt_campo, aux_rc_ctx_linha, aux_nr_linha, aux_nr_altura, g_nr_y);
      g_nr_y            := g_nr_y + aux_nr_altura;
      g_dm_pagina_vazia := false;
      g_rc_ctx_ult      := aux_rc_ctx_linha;

      -- cabeçalho de 1º nível com dm_repetir = 's' passa a abrir toda página nova
      if prm_rc_secao.cd_secao_pai is null and prm_rc_secao.dm_tipo_secao = 'C'
         and nvl(prm_rc_secao.dm_repetir, 'N') = 'S' then
        p_registra_repet(g_vt_cab, prm_rc_secao, aux_vt_campo, aux_rc_ctx_linha, aux_nr_altura);
      end if;

      -- seções filhas, com a linha corrente como contexto
      p_processa_secoes(prm_rc_secao.cd_secao, aux_rc_ctx_linha);

      exit when not aux_dm_com_sql;
    end loop;

    if aux_dm_com_sql then
      k_gerador_pdf_util.p_fecha_cursor(aux_rc_cursor);
    end if;
  exception
    when others then
      k_gerador_pdf_util.p_fecha_cursor(aux_rc_cursor);
      raise;
  end p_processa_secao;

  procedure p_processa_secoes(prm_cd_pai in relatorio_secao.cd_secao%type,
                              prm_rc_ctx in k_gerador_pdf_util.rc_contexto) is
    cursor cur_secao is
      select *
        from relatorio_secao
       where cd_relatorio = g_rc_relat.cd_relatorio
         and ((prm_cd_pai is null and cd_secao_pai is null) or cd_secao_pai = prm_cd_pai)
       order by nr_ordem, cd_secao;
  begin
    for rec in cur_secao loop
      p_processa_secao(rec, prm_rc_ctx);
    end loop;
  end p_processa_secoes;

  -- rodapés de 1º nível com dm_repetir = 's' ocupam o pé de toda página: reserva o espaço antes de começar
  procedure p_registra_rodapes is
    cursor cur_rodape is
      select *
        from relatorio_secao
       where cd_relatorio = g_rc_relat.cd_relatorio
         and cd_secao_pai is null
         and dm_tipo_secao = 'R'
         and dm_repetir = 'S'
       order by nr_ordem, cd_secao;
    aux_vt_campo  typ_vt_campo;
    aux_nr_altura number;
    aux_nr_total  number := 0;
  begin
    for rec in cur_rodape loop
      if k_gerador_pdf_util.f_avalia_condicao(rec.ds_condicao, g_rc_params) then
        aux_vt_campo  := f_carrega_campos(rec.cd_secao);
        aux_nr_altura := f_altura_bloco(rec, aux_vt_campo, g_rc_params);
        p_registra_repet(g_vt_rod, rec, aux_vt_campo, g_rc_params, aux_nr_altura);
        aux_nr_total := aux_nr_total + aux_nr_altura;
      end if;
    end loop;
    g_nr_y_max := g_nr_alt_pag - nvl(g_rc_relat.nr_margem_inf, cns_nr_margem_pad) - aux_nr_total;
  end p_registra_rodapes;

  ------------------------------------------------------------------------------
  -- montagem do documento na pl_fpdf
  ------------------------------------------------------------------------------
  procedure p_monta_documento(prm_cd_relatorio in relatorio.cd_relatorio%type,
                              prm_vt_param     in k_gerador_pdf_util.typ_vt_valor) is
    aux_ds_formato varchar2(10);
    aux_ds_orient  varchar2(1);
    aux_rc_cursor  k_gerador_pdf_util.rc_cursor;
    aux_rc_linha   k_gerador_pdf_util.rc_contexto;
    aux_rc_ctx     k_gerador_pdf_util.rc_contexto;
  begin
    begin
      select * 
        into g_rc_relat 
        from relatorio 
       where cd_relatorio = prm_cd_relatorio;
    exception
      when no_data_found then
        raise_application_error(-20902, 'Relatório ' || prm_cd_relatorio || ' não encontrado.');
    end;

    if nvl(g_rc_relat.dm_tipo, 'PDF') <> 'PDF' then
      raise_application_error(-20901, 'Relatório ' || prm_cd_relatorio || ' é do tipo ' || g_rc_relat.dm_tipo
                                      || '; este gerador só produz PDF.');
    end if;

    k_gerador_pdf_util.p_dimensao_pagina(g_rc_relat.dm_pagina, g_rc_relat.dm_orientacao,
                                         g_nr_larg_pag, g_nr_alt_pag, aux_ds_formato, aux_ds_orient);

    g_nr_x0        := nvl(g_rc_relat.nr_margem_esq, cns_nr_margem_pad);
    g_nr_larg_util := g_nr_larg_pag - g_nr_x0 - nvl(g_rc_relat.nr_margem_dir, cns_nr_margem_pad);
    g_nr_pagina    := 0;
    g_dm_pagina_vazia := true;
    g_vt_cab.delete;
    g_vt_rod.delete;
    g_rc_params  := k_gerador_pdf_util.f_ctx_de_parametros(prm_vt_param);
    g_rc_ctx_ult := g_rc_params;

    pl_fpdf.init(aux_ds_orient, 'mm', aux_ds_formato);
    pl_fpdf.setautopagebreak(false);      -- a quebra de página é controlada por essa package
    pl_fpdf.setaliasnbpages;              -- {nb} = total de páginas
    begin
      pl_fpdf.settitle(g_rc_relat.ds_titulo);
    exception
      when others then null;              -- título é metadado: não derruba o relatório
    end;

    -- procedure do banco que prepara os dados (opcional)
    if g_rc_relat.ds_procedure is not null then
      k_gerador_pdf_util.p_executa_bloco(g_rc_relat.ds_procedure, g_rc_params);
    end if;

    p_registra_rodapes;                   -- também define g_nr_y_max
    p_nova_pagina;

    if g_rc_relat.ds_sql is not null then
      k_gerador_pdf_util.p_abre_cursor(g_rc_relat.ds_sql, g_rc_params, aux_rc_cursor);
      begin
        while k_gerador_pdf_util.f_busca_linha(aux_rc_cursor, aux_rc_linha) loop
          aux_rc_ctx := k_gerador_pdf_util.f_mescla_ctx(g_rc_params, aux_rc_linha);
          p_processa_secoes(null, aux_rc_ctx);
        end loop;
        k_gerador_pdf_util.p_fecha_cursor(aux_rc_cursor);
      exception
        when others then
          k_gerador_pdf_util.p_fecha_cursor(aux_rc_cursor);
          raise;
      end;
    else
      p_processa_secoes(null, g_rc_params);
    end if;

    p_desenha_rodapes;                    -- rodapés da última página
  end p_monta_documento;

  procedure p_libera is
  begin
    begin
      pl_fpdf.reset;
    exception
      when others then null;
    end;
    g_vt_cab.delete;
    g_vt_rod.delete;
    g_rc_params.vt_valor.delete;
    g_rc_params.vt_blob.delete;
    g_rc_ctx_ult.vt_valor.delete;
    g_rc_ctx_ult.vt_blob.delete;
  end p_libera;

  ------------------------------------------------------------------------------
  -- interface
  ------------------------------------------------------------------------------
  function f_gera_relatorio(prm_cd_relatorio in relatorio.cd_relatorio%type,
                            prm_vt_param     in k_gerador_pdf_util.typ_vt_valor) return blob is
    aux_bl_pdf blob;
  begin
    p_monta_documento(prm_cd_relatorio, prm_vt_param);
    aux_bl_pdf := pl_fpdf.outputblob;
    p_libera;
    return aux_bl_pdf;
  exception
    when others then
      p_libera;
      raise;
  end f_gera_relatorio;

  -- k_relatorios.f_busca_dir_saida devolve o caminho real; o utl_file precisa do nome do directory
  function f_resolve_diretorio(prm_ds_dir in varchar2) return varchar2 is
    aux_ds_nome all_directories.directory_name%type;
  begin
    begin
      select directory_name into aux_ds_nome
        from all_directories
       where directory_name in (prm_ds_dir, upper(prm_ds_dir));
      return aux_ds_nome;
    exception
      when no_data_found then null;
    end;

    begin
      select min(directory_name) into aux_ds_nome
        from all_directories
       where rtrim(directory_path, '/\') = rtrim(prm_ds_dir, '/\');
    end;

    if aux_ds_nome is null then
      raise_application_error(-20904, 'Diretório de saída não encontrado em ALL_DIRECTORIES: ' || prm_ds_dir);
    end if;
    return aux_ds_nome;
  end f_resolve_diretorio;

  procedure p_gerar_relatorio_prcsso(prm_cd_processo in  number,
                                     prm_ds_arquivo  out varchar2) is
    cursor cur_param is
      select cd_param, ds_valor
        from table(k_relatorio.f_busca_param_prcsso(prm_cd_processo));
    aux_cd_relatorio relatorio.cd_relatorio%type;
    aux_vt_param     k_gerador_pdf_util.typ_vt_valor;
    aux_ds_diretorio varchar2(128);
  begin
    aux_cd_relatorio := k_relatorio.f_busca_relat_prcsso(prm_cd_processo);
    if aux_cd_relatorio is null then
      raise_application_error(-20902, 'Processo ' || prm_cd_processo || ' sem relatório associado.');
    end if;

    for rec in cur_param loop
      aux_vt_param(upper(rec.cd_param)) := rec.ds_valor;
    end loop;

    aux_ds_diretorio := f_resolve_diretorio(k_relatorio.f_busca_dir_saida(prm_cd_processo));

    p_monta_documento(aux_cd_relatorio, aux_vt_param);

    prm_ds_arquivo := prm_cd_processo || '_' || aux_cd_relatorio || '_'
                      || to_char(trunc(dbms_random.value(100000000, 1000000000))) || '.pdf';
    pl_fpdf.outputfile(prm_ds_arquivo, aux_ds_diretorio);
    p_libera;
  exception
    when others then
      p_libera;
      raise;
  end p_gerar_relatorio_prcsso;

  function f_gerar_relatorio_prcsso(prm_cd_processo in number) return varchar2 is
    aux_ds_arquivo varchar2(200);
  begin
    p_gerar_relatorio_prcsso(prm_cd_processo, aux_ds_arquivo);
    return aux_ds_arquivo;
  end f_gerar_relatorio_prcsso;

end k_gerador_pdf;
/
