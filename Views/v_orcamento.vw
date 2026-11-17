create or replace view v_orcamento as
  select o.cd_orcamento,
         o.dm_status,
         o.dt_lancamento,
         o.dt_validade,
         o.cd_pessoa,
         o.ds_nome,
         o.dm_pessoa,
         o.ds_documento,
         o.cd_condicao_pag,
         o.ds_observacoes,
         o.cd_vendedor,
         ot.nr_valor_total,
         ot.nr_pct_desconto,
         ot.nr_val_desconto,
         ot.nr_val_frete
    from orcamento       o,
         orcamento_total ot
   where ot.cd_orcamento = o.cd_orcamento
   
