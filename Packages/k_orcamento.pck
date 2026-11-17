create or replace package k_orcamento is

  procedure p_salvar(prm_cd_orcamento    in out orcamento.cd_orcamento%type,
                     prm_dm_status       in orcamento.dm_status%type,
                     prm_dt_lancamento   in orcamento.dt_lancamento%type,
                     prm_dt_validade     in orcamento.dt_validade%type,
                     prm_cd_pessoa       in orcamento.cd_pessoa%type,
                     prm_ds_nome         in orcamento.ds_nome%type,
                     prm_dm_pessoa       in orcamento.dm_pessoa%type,
                     prm_ds_documento    in orcamento.ds_documento%type,
                     prm_cd_condicao_pag in orcamento.cd_condicao_pag%type,
                     prm_ds_observacoes  in orcamento.ds_observacoes%type,
                     prm_cd_vendedor     in orcamento.cd_vendedor%type);
  
  procedure p_salvar_prod(prm_nr_sequencia      in out orcamento_produto.nr_sequencia%type,
                          prm_cd_orcamento      in orcamento_produto.cd_orcamento%type,
                          prm_cd_produto        in orcamento_produto.cd_produto%type,
                          prm_nr_quantidadee    in orcamento_produto.nr_quantidadee%type,
                          prm_nr_valor_unitario in orcamento_produto.nr_valor_unitario%type,
                          prm_nr_pct_desconto   in orcamento_produto.nr_pct_desconto%type,
                          prm_nr_val_desconto   in orcamento_produto.nr_val_desconto%type,
                          prm_nr_valor_total    in orcamento_produto.nr_valor_total%type,
                          prm_dm_acao           in varchar2);
  
  procedure p_calcular(prm_cd_orcamento in orcamento_produto.cd_orcamento%type);
  
  function f_calcular_total_prod(prm_nr_qtd orcamento_produto.nr_quantidadee%type,
                                 prm_nr_val_unit orcamento_produto.nr_valor_unitario%type,
                                 prm_nr_pct_desc orcamento_produto.nr_pct_desconto%type,
                                 prm_nr_val_desc orcamento_produto.nr_val_desconto%type)
    return orcamento_produto.nr_valor_total%type;

end k_orcamento;
/
create or replace package body k_orcamento is

  procedure p_salvar(prm_cd_orcamento    in out orcamento.cd_orcamento%type,
                     prm_dm_status       in orcamento.dm_status%type,
                     prm_dt_lancamento   in orcamento.dt_lancamento%type,
                     prm_dt_validade     in orcamento.dt_validade%type,
                     prm_cd_pessoa       in orcamento.cd_pessoa%type,
                     prm_ds_nome         in orcamento.ds_nome%type,
                     prm_dm_pessoa       in orcamento.dm_pessoa%type,
                     prm_ds_documento    in orcamento.ds_documento%type,
                     prm_cd_condicao_pag in orcamento.cd_condicao_pag%type,
                     prm_ds_observacoes  in orcamento.ds_observacoes%type,
                     prm_cd_vendedor     in orcamento.cd_vendedor%type)
    is
    begin
      if prm_cd_orcamento is null then
        prm_cd_orcamento := s_orcamento.nextval;
        insert
          into orcamento
              (cd_orcamento,
               dm_status,
               dt_lancamento,
               dt_validade,
               cd_pessoa,
               ds_nome,
               dm_pessoa,
               ds_documento,
               cd_condicao_pag,
               ds_observacoes,
               cd_vendedor)
        values(prm_cd_orcamento,
               prm_dm_status,
               prm_dt_lancamento,
               prm_dt_validade,
               prm_cd_pessoa,
               prm_ds_nome,
               prm_dm_pessoa,
               prm_ds_documento,
               prm_cd_condicao_pag,
               prm_ds_observacoes,
               prm_cd_vendedor);
               
        insert
          into orcamento_total
              (cd_orcamento,
               nr_valor_total)
        values(prm_cd_orcamento,
               0);
      else
        update orcamento o
           set o.dm_status       = prm_dm_status,
               o.dt_lancamento   = prm_dt_lancamento,
               o.dt_validade     = prm_dt_validade,
               o.cd_pessoa       = prm_cd_pessoa,
               o.ds_nome         = prm_ds_nome,
               o.dm_pessoa       = prm_dm_pessoa,
               o.ds_documento    = prm_ds_documento,
               o.cd_condicao_pag = prm_cd_condicao_pag,
               o.ds_observacoes  = prm_ds_observacoes,
               o.cd_vendedor     = prm_cd_vendedor
         where o.cd_orcamento = prm_cd_orcamento;
      end if;
      commit;
    end;
  
  procedure p_salvar_prod(prm_nr_sequencia      in out orcamento_produto.nr_sequencia%type,
                          prm_cd_orcamento      in orcamento_produto.cd_orcamento%type,
                          prm_cd_produto        in orcamento_produto.cd_produto%type,
                          prm_nr_quantidadee    in orcamento_produto.nr_quantidadee%type,
                          prm_nr_valor_unitario in orcamento_produto.nr_valor_unitario%type,
                          prm_nr_pct_desconto   in orcamento_produto.nr_pct_desconto%type,
                          prm_nr_val_desconto   in orcamento_produto.nr_val_desconto%type,
                          prm_nr_valor_total    in orcamento_produto.nr_valor_total%type,
                          prm_dm_acao           in varchar2)
    is
    begin
      if prm_dm_acao = 'D' then
        delete
          from orcamento_produto op
         where op.nr_sequencia = prm_nr_sequencia;
      else
        if prm_nr_sequencia is null then
          prm_nr_sequencia := s_orcamento_produto.nextval;
          insert
            into orcamento_produto
                (nr_sequencia,
                 cd_orcamento,
                 cd_produto,
                 nr_quantidadee,
                 nr_valor_unitario,
                 nr_pct_desconto,
                 nr_val_desconto,
                 nr_valor_total)
          values(prm_nr_sequencia,
                 prm_cd_orcamento,
                 prm_cd_produto,
                 prm_nr_quantidadee,
                 prm_nr_valor_unitario,
                 prm_nr_pct_desconto,
                 prm_nr_val_desconto,
                 prm_nr_valor_total);
        else
          update orcamento_produto op
             set op.cd_orcamento      = prm_cd_orcamento,
                 op.cd_produto        = prm_cd_produto,
                 op.nr_quantidadee    = prm_nr_quantidadee,
                 op.nr_valor_unitario = prm_nr_valor_unitario,
                 op.nr_pct_desconto   = prm_nr_pct_desconto,
                 op.nr_val_desconto   = prm_nr_val_desconto,
                 op.nr_valor_total    = prm_nr_valor_total
           where op.nr_sequencia = prm_nr_sequencia;
        end if;
      end if;
      commit;
    end;
  
  procedure p_calcular(prm_cd_orcamento in orcamento_produto.cd_orcamento%type)
    is
      aux_nr_total orcamento_total.nr_valor_total%type;
    begin
      select sum(op.nr_valor_total)
        into aux_nr_total
        from orcamento_produto op
       where op.cd_orcamento = prm_cd_orcamento;
      
      update orcamento_total ot
         set ot.nr_valor_total = aux_nr_total
       where ot.cd_orcamento = prm_cd_orcamento;
      commit;
    end;
  
  function f_calcular_total_prod(prm_nr_qtd orcamento_produto.nr_quantidadee%type,
                                 prm_nr_val_unit orcamento_produto.nr_valor_unitario%type,
                                 prm_nr_pct_desc orcamento_produto.nr_pct_desconto%type,
                                 prm_nr_val_desc orcamento_produto.nr_val_desconto%type)
    return orcamento_produto.nr_valor_total%type
    is
      aux_nr_total orcamento_produto.nr_valor_total%type;
    begin
      if nvl(prm_nr_qtd, 0) > 0 and nvl(prm_nr_val_unit, 0) > 0 then
        aux_nr_total := prm_nr_qtd * prm_nr_val_unit;
        if nvl(prm_nr_pct_desc, 0) > 0 then
          aux_nr_total := aux_nr_total - (aux_nr_total * (prm_nr_pct_desc / 100));
        elsif nvl(prm_nr_val_desc, 0) > 0 then
          aux_nr_total := aux_nr_total - prm_nr_val_desc;
        end if;
        return aux_nr_total;
      end if;
      return 0;
    end;
  
  
end k_orcamento;
/
