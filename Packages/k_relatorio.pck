create or replace package k_relatorio
is
  type typ_rc_param is record (cd_param varchar2(45),
                               ds_valor varchar2(4000));
  type typ_vt_param is table of typ_rc_param;

  procedure p_salvar_relat(prm_cd_relatorio   in out relatorio.cd_relatorio%type,
                           prm_ds_titulo      in relatorio.ds_titulo%type,
                           prm_dm_tipo        in relatorio.dm_tipo%type,
                           prm_dm_pagina      in relatorio.dm_pagina%type,
                           prm_dm_orientacao  in relatorio.dm_orientacao%type,
                           prm_nr_largura_pag in relatorio.nr_largura_pag%type,
                           prm_nr_altura_pag  in relatorio.nr_altura_pag%type,
                           prm_nr_margem_sup  in relatorio.nr_margem_sup%type,
                           prm_nr_margem_inf  in relatorio.nr_margem_inf%type,
                           prm_nr_margem_dir  in relatorio.nr_margem_dir%type,
                           prm_nr_margem_esq  in relatorio.nr_margem_esq%type,
                           prm_dm_borda_sup   in relatorio.dm_borda_sup%type,
                           prm_dm_borda_inf   in relatorio.dm_borda_inf%type,
                           prm_dm_borda_dir   in relatorio.dm_borda_dir%type,
                           prm_dm_borda_esq   in relatorio.dm_borda_esq%type,
                           prm_dm_cor_fundo   in relatorio.dm_cor_fundo%type,
                           prm_ds_sql         in relatorio.ds_sql%type,
                           prm_ds_procedure   in relatorio.ds_procedure%type,
                           prm_cd_processo    in out relatorio.cd_processo%type);
                           
  procedure p_salvar_rotina(prm_cd_relatorio relatorio.cd_relatorio%type,
                            prm_ds_rotina    processo.cd_rotina%type);
  
  procedure p_criar_prcsso_rel(prm_cd_relatorio relatorio.cd_relatorio%type,
                               prm_ds_nome_rel  relatorio.ds_titulo%type,
                               prm_cd_processo  out relatorio.cd_processo%type);
                               
  procedure p_config_prcsso(prm_cd_relatorio in relatorio.cd_relatorio%type,
                            prm_ds_nome_rel  in relatorio.ds_titulo%type,
                            prm_cd_processo  in out relatorio.cd_processo%type);
                            
  function f_get_val_itens_pagina(prm_nr_sequencia relatorio_pagina.nr_sequencia%type)
    return varchar2;
  
  function f_existe_relat_pagina return boolean;
  
  function f_busca_relat_prcsso(prm_cd_processo geracao_prcsso.nr_sequencia%type)
    return relatorio.cd_relatorio%type;
    
  function f_busca_param_prcsso(prm_cd_processo geracao_prcsso.nr_sequencia%type)
    return typ_vt_param pipelined;
    
  function f_busca_dir_saida(prm_cd_processo geracao_prcsso.nr_sequencia%type)
    return varchar2;
    
  procedure p_gerar_relat_prcsso(prm_cd_geracao in geracao_prcsso.nr_sequencia%type);
  
  procedure p_gerar_campos_sql_secao(prm_cd_secao relatorio_secao.cd_secao%type);

end k_relatorio;
/
create or replace package body k_relatorio
is

  procedure p_salvar_relat(prm_cd_relatorio   in out relatorio.cd_relatorio%type,
                           prm_ds_titulo      in relatorio.ds_titulo%type,
                           prm_dm_tipo        in relatorio.dm_tipo%type,
                           prm_dm_pagina      in relatorio.dm_pagina%type,
                           prm_dm_orientacao  in relatorio.dm_orientacao%type,
                           prm_nr_largura_pag in relatorio.nr_largura_pag%type,
                           prm_nr_altura_pag  in relatorio.nr_altura_pag%type,
                           prm_nr_margem_sup  in relatorio.nr_margem_sup%type,
                           prm_nr_margem_inf  in relatorio.nr_margem_inf%type,
                           prm_nr_margem_dir  in relatorio.nr_margem_dir%type,
                           prm_nr_margem_esq  in relatorio.nr_margem_esq%type,
                           prm_dm_borda_sup   in relatorio.dm_borda_sup%type,
                           prm_dm_borda_inf   in relatorio.dm_borda_inf%type,
                           prm_dm_borda_dir   in relatorio.dm_borda_dir%type,
                           prm_dm_borda_esq   in relatorio.dm_borda_esq%type,
                           prm_dm_cor_fundo   in relatorio.dm_cor_fundo%type,
                           prm_ds_sql         in relatorio.ds_sql%type,
                           prm_ds_procedure   in relatorio.ds_procedure%type,
                           prm_cd_processo    in out relatorio.cd_processo%type)
    is
    begin
      if prm_cd_relatorio is null then
        insert
          into relatorio(ds_titulo, dm_tipo, dm_pagina, dm_orientacao, nr_largura_pag, nr_altura_pag,
               nr_margem_sup, nr_margem_inf, nr_margem_dir, nr_margem_esq,
               dm_borda_sup, dm_borda_inf, dm_borda_dir, dm_borda_esq, dm_cor_fundo,
               ds_sql, ds_procedure, cd_processo)
        values(prm_ds_titulo, prm_dm_tipo, prm_dm_pagina, prm_dm_orientacao, prm_nr_largura_pag, prm_nr_altura_pag,
               prm_nr_margem_sup, prm_nr_margem_inf, prm_nr_margem_dir, prm_nr_margem_esq,
               prm_dm_borda_sup, prm_dm_borda_inf, prm_dm_borda_dir, prm_dm_borda_esq, prm_dm_cor_fundo,
               prm_ds_sql, prm_ds_procedure, prm_cd_processo)
        returning cd_relatorio into prm_cd_relatorio;
        
        p_criar_prcsso_rel(prm_cd_relatorio => prm_cd_relatorio,
                           prm_ds_nome_rel  => prm_ds_titulo,
                           prm_cd_processo  => prm_cd_processo);
                           
      else
        update relatorio r
           set r.ds_titulo      = prm_ds_titulo,
               r.dm_tipo        = prm_dm_tipo,
               r.dm_pagina      = prm_dm_pagina,
               r.dm_orientacao  = prm_dm_orientacao,
               r.nr_largura_pag = prm_nr_largura_pag,
               r.nr_altura_pag  = prm_nr_altura_pag,
               r.nr_margem_sup  = prm_nr_margem_sup,
               r.nr_margem_inf  = prm_nr_margem_inf,
               r.nr_margem_dir  = prm_nr_margem_dir,
               r.nr_margem_esq  = prm_nr_margem_esq,
               r.dm_borda_sup   = prm_dm_borda_sup,
               r.dm_borda_inf   = prm_dm_borda_inf,
               r.dm_borda_dir   = prm_dm_borda_dir,
               r.dm_borda_esq   = prm_dm_borda_esq,
               r.dm_cor_fundo   = prm_dm_cor_fundo,
               r.ds_sql         = prm_ds_sql,
               r.ds_procedure   = prm_ds_procedure,
               r.cd_processo    = prm_cd_processo
         where r.cd_relatorio = prm_cd_relatorio;
         
        update processo p
           set p.ds_prcsso = prm_ds_titulo
         where p.cd_prcsso = prm_cd_processo
           and p.ds_prcsso <> prm_ds_titulo;
      end if;
    end p_salvar_relat;
    
  procedure p_salvar_rotina(prm_cd_relatorio relatorio.cd_relatorio%type,
                            prm_ds_rotina    processo.cd_rotina%type)
    is
      aux_cd_processo processo.cd_prcsso%type;
    begin
      if prm_ds_rotina is not null then
        select r.cd_processo
          into aux_cd_processo
          from relatorio r
         where r.cd_relatorio = prm_cd_relatorio;
        
        update processo p
           set p.cd_rotina = prm_ds_rotina
         where p.cd_prcsso = aux_cd_processo;
        
      end if;
    end p_salvar_rotina;

  procedure p_criar_prcsso_rel(prm_cd_relatorio relatorio.cd_relatorio%type,
                               prm_ds_nome_rel  relatorio.ds_titulo%type,
                               prm_cd_processo  out relatorio.cd_processo%type)
    is
      aux_cd_rotina processo.cd_rotina%type;
    begin
      prm_cd_processo := 'prcsso_relat_'||prm_cd_relatorio;
      aux_cd_rotina   := k_parametro.f_valor('rotina_padrao_gerar_rel');
      
      insert
        into processo
            (cd_prcsso,
             ds_prcsso,
             cd_rotina)
      values(prm_cd_processo,
             prm_ds_nome_rel,
             aux_cd_rotina);
      
      update relatorio r
         set r.cd_processo = prm_cd_processo
       where r.cd_relatorio = prm_cd_relatorio;
      
      commit;
    end;
  
  procedure p_config_prcsso(prm_cd_relatorio in relatorio.cd_relatorio%type,
                            prm_ds_nome_rel  in relatorio.ds_titulo%type,
                            prm_cd_processo  in out relatorio.cd_processo%type)
    is
      aux_ds_url varchar2(32767);
    begin
      if prm_cd_processo is null then
        p_criar_prcsso_rel(prm_cd_relatorio => prm_cd_relatorio,
                           prm_ds_nome_rel  => prm_ds_nome_rel,
                           prm_cd_processo  => prm_cd_processo);
      end if;
      
      aux_ds_url := apex_page.get_url(p_page   => 11,
                                      p_items  => 'P11_CD_PRCSSO',
                                      p_values => prm_cd_processo);
      
      apex_util.redirect_url(aux_ds_url);
      
    end;
  
  function f_get_val_itens_pagina(prm_nr_sequencia relatorio_pagina.nr_sequencia%type)
    return varchar2
    is
      cursor cur_params
          is select rpp.cd_item_apex,
                    rpp.nr_seq_prcsso_prm
               from relatorio_pagina_param rpp
              where rpp.nr_seq_relat_pag = prm_nr_sequencia
              order by rpp.nr_seq_prcsso_prm;
      
      aux_ds_valores varchar2(32767);
    begin
      for prm in cur_params loop
        if apex_util.get_session_state(prm.cd_item_apex) is not null then
          if prm.nr_seq_prcsso_prm > 1 then
            aux_ds_valores := aux_ds_valores || k_processo.cns_ds_sep;
          end if;
          aux_ds_valores := aux_ds_valores || apex_util.get_session_state(prm.cd_item_apex);
        end if;
      end loop;
      
      return aux_ds_valores;
    end;
    
  function f_existe_relat_pagina 
    return boolean
    is
      aux_cont pls_integer;
    begin
      select count(1)
        into aux_cont
        from relatorio_pagina rp
       where rp.dm_situacao = 'A'
         and rp.cd_pagina   = v('APP_PAGE_ID');
      if nvl(aux_cont, 0) > 0 then
        return true;
      end if;
      return false;
    end;
  
  function f_busca_relat_prcsso(prm_cd_processo geracao_prcsso.nr_sequencia%type)
    return relatorio.cd_relatorio%type
    is
      aux_cd_relat relatorio.cd_relatorio%type;
    begin
      
      select r.cd_relatorio
        into aux_cd_relat
        from geracao_prcsso gp,
             relatorio      r
       where r.cd_processo   = gp.cd_prcsso
         and gp.nr_sequencia = prm_cd_processo;
       
      return aux_cd_relat;
    end f_busca_relat_prcsso;
    
  function f_busca_param_prcsso(prm_cd_processo geracao_prcsso.nr_sequencia%type)
    return typ_vt_param pipelined
    is
      cursor cur_param is
      select gpp.nr_seq_param cd_param,
             gpp.ds_valor     ds_valor
        from geracao_prcsso_prm gpp
       where gpp.nr_seq_geracao = prm_cd_processo;
      aux_rc_param typ_rc_param;
    begin
      for aux_param in cur_param loop
        aux_rc_param.cd_param := aux_param.cd_param;
        aux_rc_param.ds_valor := aux_param.ds_valor;
        pipe row(aux_rc_param);
      end loop;
      return;
    end f_busca_param_prcsso;
    
  function f_busca_dir_saida(prm_cd_processo geracao_prcsso.nr_sequencia%type)
    return varchar2
    is
    begin
      return 'DIR_TEMP';
    end f_busca_dir_saida;
  
  procedure p_gerar_relat_prcsso(prm_cd_geracao in geracao_prcsso.nr_sequencia%type)
    is
      aux_ds_arquivo   geracao_prcsso_arq.ds_nome%type;
      aux_nr_sequencia geracao_prcsso_arq.nr_sequencia%type;
    begin
      k_gerador_pdf.p_gerar_relatorio_prcsso(prm_cd_processo => prm_cd_geracao, 
                                             prm_ds_arquivo  => aux_ds_arquivo);
      
      k_processo.p_salvar_arquivo(prm_cd_geracao    => prm_cd_geracao,
                                  prm_cd_dir_oracle => f_busca_dir_saida(prm_cd_geracao),
                                  prm_ds_local      => '/tmp',
                                  prm_ds_nome       => aux_ds_arquivo,
                                  prm_ds_conteudo   => null,
                                  prm_cd_seq        => aux_nr_sequencia);
      
    exception
      when others then
        k_processo.p_salvar_erro(prm_cd_geracao, substr(dbms_utility.format_error_stack, 1, 4000));
    end p_gerar_relat_prcsso;
  
  -- Busca o sql e gera os campos com base nele
  procedure p_gerar_campos_sql_secao(prm_cd_secao relatorio_secao.cd_secao%type)
    is
      aux_cursor     integer;
      aux_qt_colunas pls_integer;
      aux_vt_colunas dbms_sql.desc_tab2;
      aux_rc_coluna  dbms_sql.desc_rec2;
      
      aux_ds_sql     relatorio_secao.ds_sql%type;
      aux_nr_altura  relatorio_secao.nr_altura%type;
      
      aux_nr_ordem   relatorio_secao_campo.nr_ordem%type := 10;
      aux_nr_pos_x   relatorio_secao_campo.nr_pos_x%type := 0;
      aux_nr_largura relatorio_secao_campo.nr_largura%type;
      aux_dm_alinham relatorio_secao_campo.dm_alinhamento%type;
      
    begin
      
      begin
        -- Busca o sql da seção
        select rs.ds_sql,
               rs.nr_altura
          into aux_ds_sql,
               aux_nr_altura
          from relatorio_secao rs
         where rs.cd_secao = prm_cd_secao;
        
        -- Se não encontrar sql na seção busca no relatório
        if aux_ds_sql is null then
          select r.ds_sql
            into aux_ds_sql
            from relatorio       r,
                 relatorio_secao rs
           where r.cd_relatorio = rs.cd_relatorio
             and rs.cd_secao    = prm_cd_secao;
          
          -- Se não encontrar no relatório dispara erro
          if aux_ds_sql is null then
            p_mostra_erro('Não foi encontrado SQL para a seção e relatório, verificar!');
          end if;
        end if;
      end;
      
      aux_cursor := dbms_sql.open_cursor;
      dbms_sql.parse(aux_cursor, aux_ds_sql, dbms_sql.native);
      dbms_sql.describe_columns2(aux_cursor, aux_qt_colunas, aux_vt_colunas);
      
      delete
        from relatorio_secao_campo rsc
       where rsc.cd_secao = prm_cd_secao;
      
      for aux_nr_col in 1 .. aux_qt_colunas loop
        aux_rc_coluna := aux_vt_colunas(aux_nr_col);
        
        if aux_rc_coluna.col_type = 2 then -- NUMBER
          aux_nr_largura := 15;
          aux_dm_alinham := 'D';
        elsif aux_rc_coluna.col_type = 12 then -- DATE
          aux_nr_largura := 20;
          aux_dm_alinham := 'C';
        else
          aux_nr_largura := 80;
          aux_dm_alinham := 'E';
        end if;
        
        insert into relatorio_secao_campo (cd_secao, ds_campo, dm_tipo, nr_ordem, nr_pos_x, nr_pos_y, nr_altura,
                                           nr_largura, ds_fonte, ds_label, dm_alinhamento, dm_borda_sup, dm_borda_inf,
                                           dm_borda_dir, dm_borda_esq, dm_expandir, dm_fonte, nr_tam_fonte)
          values (prm_cd_secao, replace(initcap(aux_rc_coluna.col_name), '_', ' '), 'COL', aux_nr_ordem, aux_nr_pos_x, 0, aux_nr_altura,
                  aux_nr_largura, aux_rc_coluna.col_name, replace(initcap(aux_rc_coluna.col_name), '_', ' '), aux_dm_alinham, 
                  k_dominio.f_val_padrao('relatorio_secao_campo', 'dm_borda_sup'), k_dominio.f_val_padrao('relatorio_secao_campo', 'dm_borda_inf'),
                  k_dominio.f_val_padrao('relatorio_secao_campo', 'dm_borda_dir'), k_dominio.f_val_padrao('relatorio_secao_campo', 'dm_borda_esq'),
                  k_dominio.f_val_padrao('relatorio_secao_campo', 'dm_expandir'), 'Helvetica', 9);
                  
        aux_nr_ordem := aux_nr_ordem + 10;
        aux_nr_pos_x := aux_nr_pos_x + aux_nr_largura;
                  
        
      end loop;
      
      dbms_sql.close_cursor(aux_cursor);
    
    exception
      when k_utils.e_regra_negocio then
        if dbms_sql.is_open(aux_cursor) then
          dbms_sql.close_cursor(aux_cursor);
        end if;
        p_mostra_erro(sqlerrm);
      
      when others then
        if dbms_sql.is_open(aux_cursor) then
          dbms_sql.close_cursor(aux_cursor);
        end if;
        raise;
    
    end p_gerar_campos_sql_secao;

end k_relatorio;
/
