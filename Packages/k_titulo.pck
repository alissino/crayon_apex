create or replace package k_titulo is

  procedure p_salvar_titulo(prm_nr_sequencia  in out titulo.nr_sequencia%type,
                            prm_dm_tipo       in     titulo.dm_tipo%type,
                            prm_cd_estab      in     titulo.cd_estab%type,
                            prm_cd_pessoa     in     titulo.cd_pessoa%type,
                            prm_dt_emissao    in     titulo.dt_emissao%type,
                            prm_nr_compet     in     titulo.nr_compet%type,
                            prm_nr_valor      in     titulo.nr_val_total%type,
                            prm_ds_observacao in     titulo.ds_observacao%type,
                            prm_ds_origem     in     titulo.ds_origem%type,
                            prm_ds_cod_origem in     titulo.ds_cod_origem%type);
                            
  procedure p_salvar_parcela(prm_nr_seq_titulo in     titulo_parcela.nr_seq_titulo%type,
                             prm_nr_parcela    in out titulo_parcela.nr_parcela%type,
                             prm_dt_vencimento in     titulo_parcela.dt_vencimento%type,
                             prm_nr_valor      in     titulo_parcela.nr_valor%type);
                             
  procedure p_salvar_baixa(prm_nr_sequencia    in out titulo_parcela_baixa.nr_sequencia%type,
                           prm_nr_seq_titulo   in     titulo_parcela_baixa.nr_seq_titulo%type,
                           prm_nr_parcela      in     titulo_parcela_baixa.nr_parcela%type,
                           prm_dt_baixa        in     titulo_parcela_baixa.dt_baixa%type,
                           prm_nr_valor        in     titulo_parcela_baixa.nr_valor%type,
                           prm_nr_juros        in     titulo_parcela_baixa.nr_juros%type,
                           prm_nr_multa        in     titulo_parcela_baixa.nr_multa%type,
                           prm_nr_desconto     in     titulo_parcela_baixa.nr_desconto%type,
                           prm_nr_acrescimo    in     titulo_parcela_baixa.nr_acrescimo%type,
                           prm_nr_seq_form_pag in     titulo_parcela_baixa.nr_seq_form_pag%type,
                           prm_ds_observacao   in     titulo_parcela_baixa.ds_observacao%type);
                           
                          

end k_titulo;
/
create or replace package body k_titulo is

  procedure p_salvar_titulo(prm_nr_sequencia  in out titulo.nr_sequencia%type,
                            prm_dm_tipo       in     titulo.dm_tipo%type,
                            prm_cd_estab      in     titulo.cd_estab%type,
                            prm_cd_pessoa     in     titulo.cd_pessoa%type,
                            prm_dt_emissao    in     titulo.dt_emissao%type,
                            prm_nr_compet     in     titulo.nr_compet%type,
                            prm_nr_valor      in     titulo.nr_val_total%type,
                            prm_ds_observacao in     titulo.ds_observacao%type,
                            prm_ds_origem     in     titulo.ds_origem%type,
                            prm_ds_cod_origem in     titulo.ds_cod_origem%type)
    is
    begin
      if prm_nr_sequencia is null then
        insert
          into titulo
              (dm_tipo,
               cd_estab,
               cd_pessoa,
               ds_origem,
               ds_cod_origem,
               dt_emissao,
               nr_compet,
               nr_val_total,
               ds_observacao,
               dm_status)
        values(prm_dm_tipo,
               prm_cd_estab,
               prm_cd_pessoa,
               prm_ds_origem,
               prm_ds_cod_origem,
               prm_dt_emissao,
               prm_nr_compet,
               prm_nr_valor,
               prm_ds_observacao,
               'A')
        returning nr_sequencia
          into prm_nr_sequencia;
      else
        update titulo t
           set t.dt_emissao    = nvl(prm_dt_emissao   , t.dt_emissao),
               t.nr_compet     = nvl(prm_nr_compet    , t.nr_compet),
               t.ds_observacao = nvl(prm_ds_observacao, t.ds_observacao)
         where t.nr_sequencia  = prm_nr_sequencia;
      end if;
    end p_salvar_titulo;
                            
  procedure p_salvar_parcela(prm_nr_seq_titulo in     titulo_parcela.nr_seq_titulo%type,
                             prm_nr_parcela    in out titulo_parcela.nr_parcela%type,
                             prm_dt_vencimento in     titulo_parcela.dt_vencimento%type,
                             prm_nr_valor      in     titulo_parcela.nr_valor%type);
                             
  procedure p_salvar_baixa(prm_nr_sequencia    in out titulo_parcela_baixa.nr_sequencia%type,
                           prm_nr_seq_titulo   in     titulo_parcela_baixa.nr_seq_titulo%type,
                           prm_nr_parcela      in     titulo_parcela_baixa.nr_parcela%type,
                           prm_dt_baixa        in     titulo_parcela_baixa.dt_baixa%type,
                           prm_nr_valor        in     titulo_parcela_baixa.nr_valor%type,
                           prm_nr_juros        in     titulo_parcela_baixa.nr_juros%type,
                           prm_nr_multa        in     titulo_parcela_baixa.nr_multa%type,
                           prm_nr_desconto     in     titulo_parcela_baixa.nr_desconto%type,
                           prm_nr_acrescimo    in     titulo_parcela_baixa.nr_acrescimo%type,
                           prm_nr_seq_form_pag in     titulo_parcela_baixa.nr_seq_form_pag%type,
                           prm_ds_observacao   in     titulo_parcela_baixa.ds_observacao%type);
                           
end k_titulo;
/
