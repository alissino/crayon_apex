create or replace package k_produto is

  procedure p_salvar_prod(prm_cd_produto      in out produto.cd_produto%type,
                          prm_ds_produto      produto.ds_produto%type,
                          prm_cd_unid_compra  produto.cd_unid_compra%type,
                          prm_cd_unid_venda   produto.cd_unid_venda%type,
                          prm_cd_unid_estoque produto.cd_unid_estoque%type,
                          prm_nr_peso         produto.nr_peso%type,
                          prm_cd_unid_peso    produto.cd_unid_peso%type,
                          prm_nr_largura      produto.nr_largura%type,
                          prm_cd_unid_largura produto.cd_unid_largura%type,
                          prm_nr_comprimento  produto.nr_comprimento%type,
                          prm_cd_unid_comprim produto.cd_unid_comprim%type,
                          prm_nr_altura       produto.nr_altura%type,
                          prm_cd_unid_altura  produto.cd_unid_altura%type,
                          prm_cd_marca        produto.cd_marca%type,
                          prm_fg_situacao     produto.fg_situacao%type);
  
  procedure p_salvar_prod_fiscal(prm_cd_produto    produto_fiscal.cd_produto%type,
                                 prm_nr_ncm        produto_fiscal.nr_ncm%type,
                                 prm_nr_cest       produto_fiscal.nr_cest%type,
                                 prm_dm_origem     produto_fiscal.dm_origem%type,
                                 prm_ds_ean        produto_fiscal.ds_ean%type,
                                 prm_ds_ean_trib   produto_fiscal.ds_ean_trib%type,
                                 prm_cd_unid_trib  produto_fiscal.cd_unid_trib%type,
                                 prm_nr_fator_conv produto_fiscal.nr_fator_conv%type);
  
  procedure p_salvar_prod_forn(prm_nr_sequencia  in out produto_fornecedor.nr_sequencia%type,
                               prm_cd_produto    produto_fornecedor.cd_produto%type,
                               prm_cd_pessoa     produto_fornecedor.cd_pessoa%type,
                               prm_ds_codigo     produto_fornecedor.ds_codigo%type,
                               prm_cd_unid_conv  produto_fornecedor.cd_unid_conv%type,
                               prm_nr_fator_conv produto_fornecedor.nr_fator_conv%type);
                               
  procedure p_salvar_prod_forn(prm_nr_sequencia  in out produto_fornecedor.nr_sequencia%type,
                               prm_cd_produto    produto_fornecedor.cd_produto%type,
                               prm_cd_pessoa     produto_fornecedor.cd_pessoa%type,
                               prm_ds_codigo     produto_fornecedor.ds_codigo%type,
                               prm_cd_unid_conv  produto_fornecedor.cd_unid_conv%type,
                               prm_nr_fator_conv produto_fornecedor.nr_fator_conv%type,
                               prm_dm_status     varchar2);
                               
  procedure p_salvar_config_est(prm_cd_produto      produto.cd_produto%type,
                                prm_fg_contrl_est   produto_confg_estoque.fg_contrl_est%type,
                                prm_cd_prod_est     produto_confg_estoque.cd_prod_est%type,
                                prm_cd_fator_conv   produto_confg_estoque.cd_fator_conv%type,
                                prm_fg_est_negativo produto_confg_estoque.fg_est_negativo%type,
                                prm_qt_estoque_min  produto_confg_estoque.qt_estoque_min%type);
  
  function f_buscar_preco(prm_cd_produto    produto.cd_produto%type,
                          prm_cd_estab      empresa_estabelecimento.cd_estab%type,
                          prm_dt_referencia date default sysdate)
    return produto_valor.nr_valor%type;
    
  function f_buscar_prod_ean(prm_ds_ean produto_fiscal.ds_ean%type)
    return produto.cd_produto%type;
  
  function f_buscar_info_prod(prm_cd_prod produto.cd_produto%type,
                              prm_dm_info varchar2)
    return varchar2;
    
  procedure p_buscar_prod_estoque(prm_cd_produto  in  produto_confg_estoque.cd_produto%type,
                                  prm_qt_mov      in  movimento_estoque.qt_movimento%type,
                                  prm_cd_prod_est out produto_confg_estoque.cd_prod_est%type,
                                  prm_qt_conv     out produto_confg_estoque.cd_fator_conv%type);

end k_produto;
/
create or replace package body k_produto is

  procedure p_salvar_prod(prm_cd_produto      in out produto.cd_produto%type,
                          prm_ds_produto      produto.ds_produto%type,
                          prm_cd_unid_compra  produto.cd_unid_compra%type,
                          prm_cd_unid_venda   produto.cd_unid_venda%type,
                          prm_cd_unid_estoque produto.cd_unid_estoque%type,
                          prm_nr_peso         produto.nr_peso%type,
                          prm_cd_unid_peso    produto.cd_unid_peso%type,
                          prm_nr_largura      produto.nr_largura%type,
                          prm_cd_unid_largura produto.cd_unid_largura%type,
                          prm_nr_comprimento  produto.nr_comprimento%type,
                          prm_cd_unid_comprim produto.cd_unid_comprim%type,
                          prm_nr_altura       produto.nr_altura%type,
                          prm_cd_unid_altura  produto.cd_unid_altura%type,
                          prm_cd_marca        produto.cd_marca%type,
                          prm_fg_situacao     produto.fg_situacao%type)
    is
    begin
      if prm_cd_produto is null then
        insert
          into produto(ds_produto,
                       cd_unid_compra,
                       cd_unid_venda,
                       cd_unid_estoque,
                       nr_peso,
                       cd_unid_peso,
                       nr_largura,
                       cd_unid_largura,
                       nr_comprimento,
                       cd_unid_comprim,
                       nr_altura,
                       cd_unid_altura,
                       cd_marca,
                       fg_situacao)
        values(prm_ds_produto,
               prm_cd_unid_compra,
               prm_cd_unid_venda,
               prm_cd_unid_estoque,
               prm_nr_peso,
               prm_cd_unid_peso,
               prm_nr_largura,
               prm_cd_unid_largura,
               prm_nr_comprimento,
               prm_cd_unid_comprim,
               prm_nr_altura,
               prm_cd_unid_altura,
               prm_cd_marca,
               prm_fg_situacao)
        returning cd_produto
             into prm_cd_produto;
      else
        update produto p
           set p.ds_produto      = prm_ds_produto,
               p.cd_unid_compra  = prm_cd_unid_compra,
               p.cd_unid_venda   = prm_cd_unid_venda,
               p.cd_unid_estoque = prm_cd_unid_estoque,
               p.nr_peso         = prm_nr_peso,
               p.cd_unid_peso    = prm_cd_unid_peso,
               p.nr_largura      = prm_nr_largura,
               p.cd_unid_largura = prm_cd_unid_largura,
               p.nr_comprimento  = prm_nr_comprimento,
               p.cd_unid_comprim = prm_cd_unid_comprim,
               p.nr_altura       = prm_nr_altura,
               p.cd_unid_altura  = prm_cd_unid_altura,
               p.cd_marca        = prm_cd_marca,
               p.fg_situacao     = prm_fg_situacao
         where cd_produto = prm_cd_produto;
      end if;
      
    end p_salvar_prod;
  
  procedure p_salvar_prod_fiscal(prm_cd_produto    produto_fiscal.cd_produto%type,
                                 prm_nr_ncm        produto_fiscal.nr_ncm%type,
                                 prm_nr_cest       produto_fiscal.nr_cest%type,
                                 prm_dm_origem     produto_fiscal.dm_origem%type,
                                 prm_ds_ean        produto_fiscal.ds_ean%type,
                                 prm_ds_ean_trib   produto_fiscal.ds_ean_trib%type,
                                 prm_cd_unid_trib  produto_fiscal.cd_unid_trib%type,
                                 prm_nr_fator_conv produto_fiscal.nr_fator_conv%type)
  is
  begin
    update produto_fiscal pf
       set pf.nr_ncm        = prm_nr_ncm,
           pf.nr_cest       = prm_nr_cest,
           pf.dm_origem     = prm_dm_origem,
           pf.ds_ean        = prm_ds_ean,
           pf.ds_ean_trib   = prm_ds_ean_trib,
           pf.cd_unid_trib  = prm_cd_unid_trib,
           pf.nr_fator_conv = prm_nr_fator_conv
     where pf.cd_produto = prm_cd_produto;
    
    if sql%rowcount = 0 then
      insert
        into produto_fiscal
            (cd_produto,
             nr_ncm,
             nr_cest,
             dm_origem,
             ds_ean,
             ds_ean_trib,
             cd_unid_trib,
             nr_fator_conv)
      values(prm_cd_produto,
             prm_nr_ncm,
             prm_nr_cest,
             prm_dm_origem,
             prm_ds_ean,
             prm_ds_ean_trib,
             prm_cd_unid_trib,
             prm_nr_fator_conv);
    end if;
  end p_salvar_prod_fiscal;
  
  procedure p_salvar_prod_forn(prm_nr_sequencia  in out produto_fornecedor.nr_sequencia%type,
                               prm_cd_produto    produto_fornecedor.cd_produto%type,
                               prm_cd_pessoa     produto_fornecedor.cd_pessoa%type,
                               prm_ds_codigo     produto_fornecedor.ds_codigo%type,
                               prm_cd_unid_conv  produto_fornecedor.cd_unid_conv%type,
                               prm_nr_fator_conv produto_fornecedor.nr_fator_conv%type)
    is
    begin
      if prm_nr_sequencia is null then
        insert
          into produto_fornecedor
              (cd_produto,
               cd_pessoa,
               ds_codigo,
               cd_unid_conv,
               nr_fator_conv)
        values(prm_cd_produto,
               prm_cd_pessoa,
               prm_ds_codigo,
               prm_cd_unid_conv,
               prm_nr_fator_conv)
        returning nr_sequencia
             into prm_nr_sequencia;
      else
        update produto_fornecedor pf
           set pf.cd_produto    = prm_cd_produto,
               pf.cd_pessoa     = prm_cd_pessoa,
               pf.ds_codigo     = prm_ds_codigo,
               pf.cd_unid_conv  = prm_cd_unid_conv,
               pf.nr_fator_conv = prm_nr_fator_conv
         where pf.nr_sequencia = prm_nr_sequencia;
      end if;
    end p_salvar_prod_forn;
  
  procedure p_salvar_prod_forn(prm_nr_sequencia  in out produto_fornecedor.nr_sequencia%type,
                               prm_cd_produto    produto_fornecedor.cd_produto%type,
                               prm_cd_pessoa     produto_fornecedor.cd_pessoa%type,
                               prm_ds_codigo     produto_fornecedor.ds_codigo%type,
                               prm_cd_unid_conv  produto_fornecedor.cd_unid_conv%type,
                               prm_nr_fator_conv produto_fornecedor.nr_fator_conv%type,
                               prm_dm_status     varchar2)
    is
    begin
      if prm_dm_status = 'D' then
        delete
          from produto_fornecedor pf
         where pf.nr_sequencia = prm_nr_sequencia;
        prm_nr_sequencia := null;
      else
        p_salvar_prod_forn(prm_nr_sequencia  => prm_nr_sequencia,
                           prm_cd_produto    => prm_cd_produto,
                           prm_cd_pessoa     => prm_cd_pessoa,
                           prm_ds_codigo     => prm_ds_codigo,
                           prm_cd_unid_conv  => prm_cd_unid_conv,
                           prm_nr_fator_conv => prm_nr_fator_conv);
      end if;
    end p_salvar_prod_forn;
  
  procedure p_salvar_config_est(prm_cd_produto      produto.cd_produto%type,
                                prm_fg_contrl_est   produto_confg_estoque.fg_contrl_est%type,
                                prm_cd_prod_est     produto_confg_estoque.cd_prod_est%type,
                                prm_cd_fator_conv   produto_confg_estoque.cd_fator_conv%type,
                                prm_fg_est_negativo produto_confg_estoque.fg_est_negativo%type,
                                prm_qt_estoque_min  produto_confg_estoque.qt_estoque_min%type)
    is
    begin
      update produto_confg_estoque pce
         set pce.fg_contrl_est   = prm_fg_contrl_est,
             pce.cd_prod_est     = prm_cd_prod_est,
             pce.cd_fator_conv   = prm_cd_fator_conv,
             pce.fg_est_negativo = prm_fg_est_negativo,
             pce.qt_estoque_min  = prm_qt_estoque_min
       where pce.cd_produto = prm_cd_produto;
      
      if sql%rowcount = 0 then
        insert
          into produto_confg_estoque
              (cd_produto,
               fg_contrl_est,
               cd_prod_est,
               cd_fator_conv,
               fg_est_negativo,
               qt_estoque_min)
        values(prm_cd_produto,
               prm_fg_contrl_est,
               prm_cd_prod_est,
               prm_cd_fator_conv,
               prm_fg_est_negativo,
               prm_qt_estoque_min);
      end if;
      
    end;
  
  function f_buscar_preco(prm_cd_produto    produto.cd_produto%type,
                          prm_cd_estab      empresa_estabelecimento.cd_estab%type,
                          prm_dt_referencia date default sysdate)
    return produto_valor.nr_valor%type
    is
      aux_nr_preco produto_valor.nr_valor%type;
    begin
      
      select pv.nr_valor
        into aux_nr_preco
        from produto_valor pv
       where pv.nr_sequencia = (select b.nr_sequencia
                                  from (select a.nr_sequencia
                                          from produto_valor a
                                         where a.cd_produto    =  prm_cd_produto
                                           and a.dt_referencia <= nvl(prm_dt_referencia, sysdate)
                                         order by a.dt_referencia desc) b
                                 where rownum = 1);
      return aux_nr_preco;
    end f_buscar_preco;
  
  function f_buscar_prod_ean(prm_ds_ean produto_fiscal.ds_ean%type)
    return produto.cd_produto%type
    is
      aux_cd_produto produto.cd_produto%type;
    begin
      select pf.cd_produto
        into aux_cd_produto
        from produto_fiscal pf
       where pf.ds_ean = prm_ds_ean
          or pf.ds_ean_trib = prm_ds_ean;
      return aux_cd_produto;
    exception
      when no_data_found or too_many_rows then
        return null;
      when others then
        raise;
    end f_buscar_prod_ean;
    
  function f_buscar_info_prod(prm_cd_prod produto.cd_produto%type,
                              prm_dm_info varchar2)
    return varchar2
    is
      aux_ds_retorno varchar2(256);
    begin
      if upper(prm_dm_info) = 'DESC' then
        select p.ds_produto
          into aux_ds_retorno
          from produto p
         where p.cd_produto = prm_cd_prod;
         
      elsif upper(prm_dm_info) = 'UND' then
        select p.cd_unid_venda
          into aux_ds_retorno
          from produto p
         where p.cd_produto = prm_cd_prod;
         
      elsif upper(prm_dm_info) = 'VLR' then
        return f_buscar_preco(prm_cd_produto    => prm_cd_prod,
                              prm_cd_estab      => f_buscar_estab_ativo,
                              prm_dt_referencia => sysdate);
      
      elsif upper(prm_dm_info) = 'UND_EST' then
        select p.cd_unid_estoque
          into aux_ds_retorno
          from produto p
         where p.cd_produto = prm_cd_prod;
                              
      else
        return null;
      end if;
      
      return aux_ds_retorno;
    
    end f_buscar_info_prod;
  
  procedure p_buscar_prod_estoque(prm_cd_produto  in  produto_confg_estoque.cd_produto%type,
                                  prm_qt_mov      in  movimento_estoque.qt_movimento%type,
                                  prm_cd_prod_est out produto_confg_estoque.cd_prod_est%type,
                                  prm_qt_conv     out produto_confg_estoque.cd_fator_conv%type)
    is
    begin
      if prm_cd_produto is null then
        p_mostra_erro('Produto não informado!');
      end if;
      
      select pce.cd_prod_est,
             pce.cd_fator_conv
        into prm_cd_prod_est,
             prm_qt_conv
        from produto_confg_estoque pce
       where pce.cd_produto = prm_cd_produto;
      
      prm_qt_conv := prm_qt_mov * nvl(prm_qt_conv, 1);
      prm_cd_prod_est := nvl(prm_cd_prod_est, prm_cd_produto);
      
      if prm_cd_produto = prm_cd_prod_est then
        return;
      end if;
      
      p_buscar_prod_estoque(prm_cd_produto  => prm_cd_prod_est,
                            prm_qt_mov      => prm_qt_conv,
                            prm_cd_prod_est => prm_cd_prod_est,
                            prm_qt_conv     => prm_qt_conv);
      
      
    end p_buscar_prod_estoque;
                                   
end k_produto;
/
