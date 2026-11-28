create or replace package k_processo
is
  e_validacao exception;
  subtype typ_ds_erro is varchar2(4000);
  cns_ds_sep constant k_lista.typ_separador := '&';
  
  -- Salva a geração do processo
  procedure p_salvar(prm_cd_prcsso        in  geracao_prcsso.cd_prcsso%type,
                     prm_dt_geracao       in  geracao_prcsso.dt_geracao%type,
                     prm_cd_usuario       in  geracao_prcsso.cd_usuario%type,
                     prm_dm_geracao       in  geracao_prcsso.dm_geracao%type,
                     prm_cd_prcsso_origem in  geracao_prcsso.cd_prcsso_origem%type,
                     prm_cd_geracao       out geracao_prcsso.nr_sequencia%type);
  
  -- Salva o parâmetro da geração
  procedure p_salvar_param(prm_cd_geracao in geracao_prcsso_prm.nr_seq_geracao%type,
                           prm_nr_seq_prm in geracao_prcsso_prm.nr_seq_param%type,
                           prm_ds_valor   in geracao_prcsso_prm.ds_valor%type);
  
  -- Realiza o processamento
  procedure p_processar(prm_cd_geracao in geracao_prcsso.nr_sequencia%type,
                        prm_dm_geracao in geracao_prcsso.dm_geracao%type   default null,
                        prm_ds_sessao  in varchar2                         default null);
  
  -- Busca o valor do parâmetro
  procedure p_buscar_prm(prm_cd_geracao   in  geracao_prcsso_prm.nr_seq_geracao%type,
                         prm_nr_sequencia in  geracao_prcsso_prm.nr_seq_param%type,
                         prm_ds_valor     out geracao_prcsso_prm.ds_valor%type);
  
  function f_buscar_prm(prm_cd_geracao   in  geracao_prcsso_prm.nr_seq_geracao%type,
                        prm_nr_sequencia in  geracao_prcsso_prm.nr_seq_param%type)
    return geracao_prcsso_prm.ds_valor%type;
  
  -- Salva o erro ocorrido no processo
  procedure p_salvar_erro(prm_cd_geracao in geracao_prcsso_prm.nr_seq_geracao%type,
                          prm_ds_erro    in geracao_prcsso_err.ds_erro%type);
  
  -- Valida o processo antes do processamento
  procedure p_validar(prm_cd_geracao in  geracao_prcsso_prm.nr_seq_geracao%type,
                      prm_ds_erro    out typ_ds_erro);
  
  -- Busca o processo ativo
  function f_buscar_ativo return geracao_prcsso.nr_sequencia%type;
  
  -- Busca o estabelecimento da geração do processo
  function f_buscar_estab_prcsso(prm_cd_geracao in  geracao_prcsso.nr_sequencia%type)
    return geracao_prcsso.cd_estabelecimento%type;
  
  -- Busca o usuário da geração do processo
  function f_buscar_usuario_prcsso(prm_cd_geracao in  geracao_prcsso.nr_sequencia%type)
    return geracao_prcsso.cd_usuario%type;
  
  -- Processa imediatamente, a ser utilizado pela rotinas pl/sql
  procedure p_processar_agora(prm_cd_prcsso     in  geracao_prcsso.cd_prcsso%type,
                              prm_cd_prcsso_ori in  geracao_prcsso.cd_prcsso_origem%type,
                              prm_ds_params     in  varchar2,
                              prm_cd_geracao    out geracao_prcsso.nr_sequencia%type,
                              prm_vf_erro       out boolean);
  
  procedure p_buscar_select(prm_cd_geracao in  geracao_prcsso.nr_sequencia%type,
                            prm_ds_select  out processo.ds_select%type);
                            
  procedure p_salvar_arquivo(prm_cd_geracao    geracao_prcsso_arq.nr_seq_prcsso%type,
                             prm_cd_dir_oracle geracao_prcsso_arq.cd_dir_oracle%type,
                             prm_ds_local      geracao_prcsso_arq.ds_local%type,
                             prm_ds_nome       geracao_prcsso_arq.ds_nome%type,
                             prm_ds_conteudo   geracao_prcsso_arq.ds_conteudo%type,
                             prm_cd_seq        out geracao_prcsso_arq.nr_sequencia%type);
                             
  procedure p_salvar_arquivo(prm_cd_geracao geracao_prcsso_arq.nr_seq_prcsso%type,
                             prm_cd_arquivo geracao_prcsso_arq.cd_arquivo%type);
  
  /* APEX */
  
  function f_montar_tela(prm_cd_processo processo.cd_prcsso%type,
                         prm_ds_params   varchar2 default null)
    return clob;
  
  procedure p_gerar_processo_apex(prm_cd_prcsso  in  processo.cd_prcsso%type,
                                  prm_dm_geracao in  geracao_prcsso.dm_geracao%type default 'I',
                                  prm_cd_geracao out geracao_prcsso.nr_sequencia%type,
                                  prm_ds_erro    out varchar2);
  
  procedure p_download_arq_apex(prm_cd_arquivo geracao_prcsso_arq.nr_sequencia%type);
                             

end k_processo;
/
create or replace package body k_processo
is
  aux_cd_prcsso geracao_prcsso.nr_sequencia%type;
  
  procedure p_definir_prcsso(prm_cd_geracao in geracao_prcsso.nr_sequencia%type)
    is
    begin
      aux_cd_prcsso := prm_cd_geracao;
    end p_definir_prcsso;
    
  procedure p_inicio
    is
    begin
      update geracao_prcsso gp
         set gp.dt_inicio    = current_timestamp(6)
       where gp.nr_sequencia = f_buscar_ativo;
    end p_inicio;
  
  procedure p_termino
    is
    begin
      update geracao_prcsso gp
         set gp.dt_termino   = current_timestamp(6),
             gp.fg_erro      = (select case count(1)
                                         when 0 then 'N'
                                         else 'S'
                                       end
                                  from geracao_prcsso_err gpe
                                 where gpe.nr_seq_geracao = gp.nr_sequencia)
       where gp.nr_sequencia = f_buscar_ativo;
    end p_termino;
  
  procedure p_salvar(prm_cd_prcsso        in  geracao_prcsso.cd_prcsso%type,
                     prm_dt_geracao       in  geracao_prcsso.dt_geracao%type,
                     prm_cd_usuario       in  geracao_prcsso.cd_usuario%type,
                     prm_dm_geracao       in  geracao_prcsso.dm_geracao%type,
                     prm_cd_prcsso_origem in  geracao_prcsso.cd_prcsso_origem%type,
                     prm_cd_geracao       out geracao_prcsso.nr_sequencia%type)
    is
      aux_rg_geracao geracao_prcsso%rowtype;
      aux_cd_usuario geracao_prcsso.cd_usuario%type := prm_cd_usuario;
    begin
      if prm_cd_prcsso_origem is not null then
        select gp.cd_usuario
          into aux_cd_usuario
          from geracao_prcsso gp
         where gp.nr_sequencia = prm_cd_prcsso_origem;
      end if;
    
      aux_rg_geracao.nr_sequencia       := s_grc_prcsso.nextval;
      aux_rg_geracao.cd_prcsso          := prm_cd_prcsso;
      aux_rg_geracao.dt_geracao         := prm_dt_geracao;
      aux_rg_geracao.cd_usuario         := aux_cd_usuario;
      aux_rg_geracao.dm_geracao         := prm_dm_geracao;
      aux_rg_geracao.cd_prcsso_origem   := prm_cd_prcsso_origem;
      aux_rg_geracao.dt_criacao         := sysdate;
      aux_rg_geracao.fg_erro            := k_dominio.f_val_padrao('geracao_prcsso', 'fg_erro');
      aux_rg_geracao.cd_estabelecimento := k_empresa.f_buscar_estab_ativo;
      
      insert 
        into geracao_prcsso
      values aux_rg_geracao;
      
      prm_cd_geracao := aux_rg_geracao.nr_sequencia;
      
    end p_salvar;
                     
  procedure p_salvar_param(prm_cd_geracao in geracao_prcsso_prm.nr_seq_geracao%type,
                           prm_nr_seq_prm in geracao_prcsso_prm.nr_seq_param%type,
                           prm_ds_valor   in geracao_prcsso_prm.ds_valor%type)
    is
      aux_rg_grcprcprm geracao_prcsso_prm%rowtype;
    begin
      select gp.cd_prcsso
        into aux_rg_grcprcprm.cd_prcsso
        from geracao_prcsso gp
       where gp.nr_sequencia = prm_cd_geracao;
      
      aux_rg_grcprcprm.nr_seq_geracao := prm_cd_geracao;
      aux_rg_grcprcprm.nr_seq_param   := prm_nr_seq_prm;
      aux_rg_grcprcprm.ds_valor       := prm_ds_valor;
      
      insert
        into geracao_prcsso_prm
      values aux_rg_grcprcprm;
      
    end p_salvar_param;
    
  function f_carregar_vetor_sessao
    return varchar2
    is
      aux_ds_sessao varchar2(4000);
      aux_ds_valor  varchar2(255);
      
      cursor cur_sessao is
      select item_name    as variavel,
             v(item_name) as valor
        from apex_application_items
       where application_id = v('APP_ID')
       union
      select attribute    as variavel,
             value        as valor
        from session_context;
        
    begin
      for aux_var in cur_sessao loop
        aux_ds_valor := aux_var.variavel||'='||aux_var.valor;
        if aux_ds_sessao is not null then
          aux_ds_sessao := aux_ds_sessao || cns_ds_sep;
        end if;
        aux_ds_sessao := aux_ds_sessao || aux_ds_valor;
      end loop;
      
      return aux_ds_sessao;
    end f_carregar_vetor_sessao;
  
  procedure p_carregar_sessao(prm_ds_sessao varchar2)
    is
      aux_ds_grupo     varchar2(255);
      aux_ds_chave     varchar2(45);
      aux_ds_valor     varchar2(100);
      aux_nr_pos_igual pls_integer;
      aux_nr_index     pls_integer;
    begin
      if prm_ds_sessao is null then
        return;
      end if;
      
      apex_session.create_session(p_app_id   => 100,
                                  p_page_id  => 0,
                                  p_username => 'ALISSINO');
      
      loop
        aux_ds_grupo := regexp_substr(prm_ds_sessao, '[^&]+', 1, aux_nr_index);
        exit when aux_ds_grupo is null;
        
        aux_nr_pos_igual := instr(aux_ds_grupo, '=');
        
        if aux_nr_pos_igual > 0 then
          aux_ds_chave := substr(aux_ds_grupo, 1, aux_nr_pos_igual - 1);
          aux_ds_valor := substr(aux_ds_grupo, aux_nr_pos_igual + 1);
          
          apex_util.set_session_state(p_name   => aux_ds_chave,
                                      p_value  => aux_ds_valor);
          
        end if;
        
      end loop;
      
      
    end p_carregar_sessao;
  
  procedure p_processar(prm_cd_geracao in geracao_prcsso.nr_sequencia%type,
                        prm_dm_geracao in geracao_prcsso.dm_geracao%type   default null,
                        prm_ds_sessao  in varchar2                         default null)
    is
      aux_ds_sql    varchar2(4000);
      aux_cd_rotina processo.cd_rotina%type;
      aux_ds_job    varchar(26);
      aux_dt_prcsso date;
      aux_dm_modo   geracao_prcsso.dm_geracao%type;
      aux_ds_sessao varchar2(4000);
    begin
      select p.cd_rotina,
             gp.dm_geracao
        into aux_cd_rotina,
             aux_dm_modo
        from processo       p,
             geracao_prcsso gp
       where gp.cd_prcsso    = p.cd_prcsso
         and gp.nr_sequencia = prm_cd_geracao;
      
      if nvl(prm_dm_geracao, aux_dm_modo) = 'I' then
        
        p_carregar_sessao(prm_ds_sessao);
      
        p_definir_prcsso(prm_cd_geracao);
        p_inicio;
        begin
          aux_ds_sql := 'begin '||aux_cd_rotina||'(:1); end;';
          execute immediate aux_ds_sql 
            using prm_cd_geracao;
        exception
          when others then
            p_salvar_erro(prm_cd_geracao, substr(dbms_utility.format_error_stack, 1, 4000));
        end;
        p_definir_prcsso(prm_cd_geracao);
        p_termino;
      else
        aux_ds_job := 'j_prc_'||prm_cd_geracao;
        
        select gp.dt_geracao
          into aux_dt_prcsso
          from geracao_prcsso gp
         where gp.nr_sequencia = prm_cd_geracao;
          
        dbms_scheduler.create_job(job_name            => aux_ds_job,
                                  job_type            => 'STORED_PROCEDURE',
                                  job_action          => 'k_processo.p_processar',
                                  number_of_arguments => 3,
                                  start_date          => aux_dt_prcsso,
                                  enabled             => false,
                                  auto_drop           => true);
        dbms_scheduler.set_job_argument_value(job_name          => aux_ds_job,
                                              argument_position => 1,
                                              argument_value    => prm_cd_geracao);
        dbms_scheduler.set_job_argument_value(job_name          => aux_ds_job,
                                              argument_position => 2,
                                              argument_value    => 'I');
        dbms_scheduler.set_job_argument_value(job_name          => aux_ds_job,
                                              argument_position => 3,
                                              argument_value    => f_carregar_vetor_sessao);

        dbms_scheduler.enable(aux_ds_job);
        
        update geracao_prcsso gp
           set gp.cd_job = aux_ds_job
         where gp.nr_sequencia = prm_cd_geracao;
        
      end if;
      
    exception
      when others then
        p_salvar_erro(prm_cd_geracao => prm_cd_geracao, 
                      prm_ds_erro    => dbms_utility.format_error_stack);
      
    end p_processar;
  
  procedure p_buscar_prm(prm_cd_geracao   in  geracao_prcsso_prm.nr_seq_geracao%type,
                         prm_nr_sequencia in  geracao_prcsso_prm.nr_seq_param%type,
                         prm_ds_valor     out geracao_prcsso_prm.ds_valor%type)
    is
    begin
      select ds_valor
        into prm_ds_valor
        from geracao_prcsso_prm gpp,
             geracao_prcsso     gp
       where gpp.nr_seq_geracao = gp.nr_sequencia
         and gpp.cd_prcsso      = gp.cd_prcsso
         and gpp.nr_seq_geracao = prm_cd_geracao
         and gpp.nr_seq_param   = prm_nr_sequencia;
    exception
      when no_data_found then
        select pp.ds_val_padrao
          into prm_ds_valor
          from processo_param pp,
               geracao_prcsso gp
         where pp.cd_prcsso    = gp.cd_prcsso
           and gp.nr_sequencia = prm_cd_geracao
           and pp.nr_sequencia = prm_nr_sequencia;
      when others then
        raise;
    end;
    
  function f_buscar_prm(prm_cd_geracao   in  geracao_prcsso_prm.nr_seq_geracao%type,
                        prm_nr_sequencia in  geracao_prcsso_prm.nr_seq_param%type)
    return geracao_prcsso_prm.ds_valor%type
    is
      aux_ds_valor geracao_prcsso_prm.ds_valor%type;
    begin
      p_buscar_prm(prm_cd_geracao   => prm_cd_geracao,
                   prm_nr_sequencia => prm_nr_sequencia,
                   prm_ds_valor     => aux_ds_valor);
      return aux_ds_valor;
    end f_buscar_prm;
    
  procedure p_salvar_erro(prm_cd_geracao in geracao_prcsso_prm.nr_seq_geracao%type,
                          prm_ds_erro    in geracao_prcsso_err.ds_erro%type)
    is
      pragma autonomous_transaction;
      aux_rg_erro geracao_prcsso_err%rowtype;
    begin
      aux_rg_erro.nr_sequencia   := s_grc_prcsso_err.nextval;
      aux_rg_erro.nr_seq_geracao := prm_cd_geracao;
      aux_rg_erro.dt_erro        := sysdate;
      aux_rg_erro.ds_erro        := prm_ds_erro;
      aux_rg_erro.cd_usuario     := f_buscar_usuario_ativo;
      
      insert 
        into geracao_prcsso_err
      values aux_rg_erro;
      
      commit;
    end p_salvar_erro;
  
  procedure p_validar(prm_cd_geracao in  geracao_prcsso_prm.nr_seq_geracao%type,
                      prm_ds_erro    out typ_ds_erro)
    is
      cursor cur_params is
      select pp.nr_sequencia,
             pp.fg_obrigatorio,
             pp.ds_label
        from geracao_prcsso gp,
             processo_param pp
       where pp.cd_prcsso    = gp.cd_prcsso
         and gp.nr_sequencia = prm_cd_geracao;
         
      aux_ds_valor geracao_prcsso_prm.ds_valor%type;
    begin
      for reg_param in cur_params loop
        p_buscar_prm(prm_cd_geracao, reg_param.nr_sequencia, aux_ds_valor);
        
        if aux_ds_valor is null and reg_param.fg_obrigatorio = 'S' then
          prm_ds_erro := prm_ds_erro || k_expressao.f_buscar_expr(2, k_expressao.t_params(reg_param.ds_label));
        end if;
      end loop;
      
    end p_validar;
  
  function f_buscar_ativo 
    return geracao_prcsso.nr_sequencia%type
    is
    begin
      return aux_cd_prcsso;
    end;
  
  function f_buscar_estab_prcsso(prm_cd_geracao in  geracao_prcsso.nr_sequencia%type)
    return geracao_prcsso.cd_estabelecimento%type
    is
      aux_cd_estab geracao_prcsso.cd_estabelecimento%type;
    begin
      select gp.cd_estabelecimento
        into aux_cd_estab
        from geracao_prcsso gp
       where gp.nr_sequencia = prm_cd_geracao;
      return aux_cd_estab;
    exception
      when no_data_found or too_many_rows then
        return null;
      when others then
        raise;
    end f_buscar_estab_prcsso;
  
  function f_buscar_usuario_prcsso(prm_cd_geracao in  geracao_prcsso.nr_sequencia%type)
    return geracao_prcsso.cd_usuario%type
    is
      aux_cd_usuario geracao_prcsso.cd_usuario%type;
    begin
      select gp.cd_usuario
        into aux_cd_usuario
        from geracao_prcsso gp
       where gp.nr_sequencia = prm_cd_geracao;
      return aux_cd_usuario;
    end f_buscar_usuario_prcsso;
    
  procedure p_processar_agora(prm_cd_prcsso     in  geracao_prcsso.cd_prcsso%type,
                              prm_cd_prcsso_ori in  geracao_prcsso.cd_prcsso_origem%type,
                              prm_ds_params     in  varchar2,
                              prm_cd_geracao    out geracao_prcsso.nr_sequencia%type,
                              prm_vf_erro       out boolean)
    is
      pragma autonomous_transaction;
      aux_vt_params k_lista.typ_lista;
    begin
      -- Cria a lista de parâmtros
      k_lista.p_criar_lista(prm_ds_params, aux_vt_params, cns_ds_sep, false);
      -- Cria a geração
      p_salvar(prm_cd_prcsso        => prm_cd_prcsso,
               prm_dt_geracao       => sysdate,
               prm_cd_usuario       => f_buscar_usuario_ativo,
               prm_dm_geracao       => 'I',
               prm_cd_prcsso_origem => prm_cd_prcsso_ori,
               prm_cd_geracao       => prm_cd_geracao);
      
      for aux_i in 1 .. aux_vt_params.count loop
        -- Salva os parâmetros
        p_salvar_param(prm_cd_geracao => prm_cd_geracao,
                       prm_nr_seq_prm => aux_i,
                       prm_ds_valor   => aux_vt_params(aux_i));
      end loop;
      
      commit;
      -- Processa a geração
      p_processar(prm_cd_geracao);
      commit;
      -- Verifica erros
      select case count(1)
               when 0 then false
               else true
             end
        into prm_vf_erro
        from geracao_prcsso_err gpe
       where gpe.nr_seq_geracao = prm_cd_geracao;
      
    end p_processar_agora;
  
  procedure p_buscar_select(prm_cd_geracao in  geracao_prcsso.nr_sequencia%type,
                            prm_ds_select  out processo.ds_select%type)
    is
    begin
      select p.ds_select
        into prm_ds_select
        from geracao_prcsso gp,
             processo       p
       where gp.cd_prcsso    = p.cd_prcsso
         and gp.nr_sequencia = prm_cd_geracao;
    end;
  
  procedure p_salvar_arquivo(prm_cd_geracao    geracao_prcsso_arq.nr_seq_prcsso%type,
                             prm_cd_dir_oracle geracao_prcsso_arq.cd_dir_oracle%type,
                             prm_ds_local      geracao_prcsso_arq.ds_local%type,
                             prm_ds_nome       geracao_prcsso_arq.ds_nome%type,
                             prm_ds_conteudo   geracao_prcsso_arq.ds_conteudo%type,
                             prm_cd_seq        out geracao_prcsso_arq.nr_sequencia%type)
  is
    aux_ds_conteudo geracao_prcsso_arq.ds_conteudo%type := prm_ds_conteudo;
  begin
    insert
      into geracao_prcsso_arq
          (nr_seq_prcsso,
           dt_geracao,
           cd_dir_oracle,
           ds_local,
           ds_nome,
           ds_conteudo)
    values(prm_cd_geracao,
           sysdate,
           prm_cd_dir_oracle,
           prm_ds_local,
           prm_ds_nome,
           prm_ds_conteudo)
    returning nr_sequencia into prm_cd_seq;
    
    if prm_ds_conteudo is not null and dbms_lob.istemporary(aux_ds_conteudo) = 1 then
      dbms_lob.freetemporary(aux_ds_conteudo);
    end if;
    
  end;
  
  procedure p_salvar_arquivo(prm_cd_geracao geracao_prcsso_arq.nr_seq_prcsso%type,
                             prm_cd_arquivo geracao_prcsso_arq.cd_arquivo%type)
    is
      aux_cd_dir_oracle geracao_prcsso_arq.cd_dir_oracle%type;
      aux_ds_local      geracao_prcsso_arq.ds_local%type;
      aux_ds_nome       geracao_prcsso_arq.ds_nome%type;
      aux_cd_seq        geracao_prcsso_arq.nr_sequencia%type;
    begin
      select a.ds_ora_dir,
             a.ds_path,
             a.ds_nome || '.' || a.ds_extencao
        into aux_cd_dir_oracle,
             aux_ds_local,
             aux_ds_nome
        from arquivo a
       where a.cd_arquivo = prm_cd_arquivo;
      
      p_salvar_arquivo(prm_cd_geracao    => prm_cd_geracao,
                       prm_cd_dir_oracle => aux_cd_dir_oracle,
                       prm_ds_local      => aux_ds_local,
                       prm_ds_nome       => aux_ds_nome,
                       prm_ds_conteudo   => null,
                       prm_cd_seq        => aux_cd_seq);
      
      update geracao_prcsso_arq gpa
         set gpa.cd_arquivo = prm_cd_arquivo
       where gpa.nr_sequencia = aux_cd_seq;
      
    end;
    
  function f_montar_tela(prm_cd_processo processo.cd_prcsso%type,
                         prm_ds_params   varchar2 default null)
    return clob
    is
      cns_ds_txt    constant varchar2(3) := 'edt'; -- text field
      cns_ds_sel    constant varchar2(3) := 'cmb'; -- select list
      cns_ds_lov    constant varchar2(3) := 'lov'; -- popup lov
      aux_ds_html   clob;
      aux_ds_campo  varchar2(32767);
      aux_ds_atrib  varchar2(200);
      aux_ds_id     varchar2(60);
      aux_ds_classe varchar2(200);
      aux_fg_obrig  boolean;
      aux_vt_params k_lista.typ_lista := k_lista.typ_lista();
      
      cursor cur_param is
      select p.nr_sequencia, 
             p.dm_componente, 
             p.ds_label, 
             p.fg_obrigatorio,
             p.ds_sql, 
             p.ds_mascara, 
             p.ds_val_padrao, 
             p.cd_dominio
        from processo_param p
       where p.cd_prcsso = prm_cd_processo
       order by p.nr_sequencia;
       
      function f_query_lov(prm_ds_sql     in varchar2,
                           prm_cd_dominio in varchar2) 
        return varchar2 
        is
        begin
          if prm_ds_sql is not null then
            return prm_ds_sql;
          end if;
          return 'select ds_mascara d, ds_valor r '
              || '  from dominio_valor '
              || ' where cd_dominio = ''' || replace(prm_cd_dominio, '''', '''''') || ''''
              || ' order by 1';
        end f_query_lov;
        
      function f_valor_prm(prm_nr_prm number,
                           prm_ds_pdr varchar2)
        return varchar2
        is
        begin
          if aux_vt_params.exists(prm_nr_prm) then
            if aux_vt_params(prm_nr_prm) is not null then
               return aux_vt_params(prm_nr_prm);
            end if;
            return prm_ds_pdr;
          end if;
          return prm_ds_pdr;
        exception
          when others then
            return prm_ds_pdr;
        end f_valor_prm;
        
    begin
      
      if prm_ds_params is not null then
        k_lista.p_criar_lista(prm_ds_string    => prm_ds_params,
                              prm_vt_lista     => aux_vt_params,
                              prm_ds_separador => k_processo.cns_ds_sep,
                              prm_vf_trim      => false);
      end if;  
    
      dbms_lob.createtemporary(aux_ds_html, true);

      aux_ds_html := '<div class="t-Form t-Form--stretchInputs">'
                  || '<div class="container"><div class="row">';

      for r in cur_param loop
        aux_ds_id    := 'p' || r.nr_sequencia;
        aux_fg_obrig := r.fg_obrigatorio in ('S','Y');
        aux_ds_atrib := case when aux_fg_obrig
                             then 'required="required" aria-required="true"' end;
        aux_ds_classe := 't-Form-fieldContainer t-Form-fieldContainer--floatingLabel apex-item-wrapper'
                      || case when aux_fg_obrig then ' is-required' end;

        if r.dm_componente = cns_ds_sel then
          aux_ds_campo := aux_ds_campo ||
            apex_item.select_list_from_query(
              p_idx        => 1,
              p_value      => f_valor_prm(r.nr_sequencia, r.ds_val_padrao), /*r.ds_val_padrao,*/
              p_query      => f_query_lov(r.ds_sql, r.cd_dominio),
              p_attributes => aux_ds_atrib || ' class="selectlist apex-item-select"',
              p_show_null  => case when aux_fg_obrig then 'NO' else 'YES' end,
              p_null_value => '',
              p_null_text  => '- Selecione -',
              p_item_id    => aux_ds_id,
              p_item_label => r.ds_label);

        elsif r.dm_componente = cns_ds_lov then
          aux_ds_campo := aux_ds_campo ||
            apex_item.popup_from_query(
              p_idx        => 1,
              p_value      => f_valor_prm(r.nr_sequencia, r.ds_val_padrao), /*r.ds_val_padrao,*/
              p_lov_query  => f_query_lov(r.ds_sql, r.cd_dominio),
              p_width      => 40,
              p_max_length => 255,
              p_attributes => aux_ds_atrib || ' class="apex-item-text"',
              p_item_id    => aux_ds_id);

        else
          aux_ds_campo := aux_ds_campo ||
            apex_item.text(
              p_idx        => 1,
              p_value      => f_valor_prm(r.nr_sequencia, r.ds_val_padrao), /*r.ds_val_padrao,*/
              p_size       => 40,
              p_maxlength  => 255,
              p_attributes => aux_ds_atrib
                           || case when r.ds_mascara is not null
                                   then ' placeholder="' || apex_escape.html_attribute(r.ds_mascara) || '"' end
                           || ' class="text_field apex-item-text"',
              p_item_id    => aux_ds_id,
              p_item_label => r.ds_label);
        end if;

        aux_ds_html := aux_ds_html ||
          '<div class="col col-6">' ||
            '<div class="' || aux_ds_classe || '">' ||
              '<div class="t-Form-labelContainer">' ||
                '<label for="' || aux_ds_id || '" class="t-Form-label">' ||
                  apex_escape.html(r.ds_label) ||
                  case when aux_fg_obrig
                       then '<span class="u-VisuallyHidden"> (obrigatório)</span>' end ||
                '</label>' ||
              '</div>' ||
              '<div class="t-Form-inputContainer"><div class="t-Form-itemWrapper">' ||
                aux_ds_campo ||
              '</div></div>' ||
            '</div>' ||
          '</div>';
      end loop;

      aux_ds_html := aux_ds_html || '</div></div></div>';
      return aux_ds_html;
    end f_montar_tela;
  
  procedure p_gerar_processo_apex(prm_cd_prcsso  in  processo.cd_prcsso%type,
                                  prm_dm_geracao in  geracao_prcsso.dm_geracao%type default 'I',
                                  prm_cd_geracao out geracao_prcsso.nr_sequencia%type,
                                  prm_ds_erro    out varchar2)
    is
    begin
      p_salvar(prm_cd_prcsso        => prm_cd_prcsso,
               prm_dt_geracao       => sysdate,
               prm_cd_usuario       => f_buscar_usuario_ativo,
               prm_dm_geracao       => prm_dm_geracao,
               prm_cd_prcsso_origem => null,
               prm_cd_geracao       => prm_cd_geracao);
      
      for aux_nr_prm in 1 .. apex_application.g_f01.count loop
        p_salvar_param(prm_cd_geracao => prm_cd_geracao,
                       prm_nr_seq_prm => aux_nr_prm,
                       prm_ds_valor   => apex_application.g_f01(aux_nr_prm));
      end loop;
      
      p_validar(prm_cd_geracao => prm_cd_geracao, prm_ds_erro => prm_ds_erro);
      
      if prm_ds_erro is not null then
        p_mostra_erro(prm_ds_erro);
      end if;
      
      commit;
      
      p_processar(prm_cd_geracao => prm_cd_geracao);
      
      if prm_dm_geracao <> 'I' then
        k_expressao.p_mostra_msg(1, k_expressao.t_params(prm_cd_geracao));
      end if;
      
    exception
      when others then
        rollback;
        raise;
    end;
    
  procedure p_download_arq_apex(prm_cd_arquivo geracao_prcsso_arq.nr_sequencia%type)
    is
      aux_ds_conteudo blob;
      aux_bfile       bfile;
      aux_mime        varchar2(255) := 'application/octet-stream';
      aux_ds_arquivo  varchar2(256);
      aux_cd_dir      varchar2(45);
    begin 
      select gpa.cd_dir_oracle,
             gpa.ds_nome,
             gpa.ds_conteudo
        into aux_cd_dir,
             aux_ds_arquivo,
             aux_ds_conteudo
        from geracao_prcsso_arq gpa
       where gpa.nr_sequencia = prm_cd_arquivo;
      
      if aux_ds_conteudo is null then
        -- 1. identify the file on the physical server
        aux_bfile := bfilename(aux_cd_dir, aux_ds_arquivo);
        
        if dbms_lob.fileexists(aux_bfile) = 1 then
          -- 2. open bfile and load it into a blob
          dbms_lob.fileopen(aux_bfile, dbms_lob.file_readonly);
          dbms_lob.createtemporary(aux_ds_conteudo, true);
          dbms_lob.loadfromfile(aux_ds_conteudo, aux_bfile, dbms_lob.getlength(aux_bfile));
          dbms_lob.fileclose(aux_bfile);
        else
          htp.p('File not found');
          return;
        end if;
      end if;
      
      sys.htp.init;
      sys.owa_util.mime_header(aux_mime, false);
      sys.htp.p('Content-length: ' || sys.dbms_lob.getlength(aux_ds_conteudo));
      sys.htp.p('Content-Disposition: attachment; filename="' || aux_ds_arquivo || '"');
      sys.owa_util.http_header_close;
          
      -- 4. download file
      sys.wpg_docload.download_file(aux_ds_conteudo);
          
      -- 5. stop apex engine to prevent page rendering
      apex_application.stop_apex_engine;
      
    exception
      when others then
        raise;
    end;
  
end k_processo;
/
