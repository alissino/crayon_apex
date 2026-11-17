create or replace view v_movimento_estoque as
  select me.nr_sequencia,
         p.cd_produto,
         p.ds_produto,
         p.cd_unid_estoque,
         le.cd_local,
         le.ds_local,
         le.cd_estab,
         k_empresa.f_buscar_razao_social_estab(le.cd_estab) ds_razao_soc_estab,
         me.dm_movimento,
         me.dt_movimento,
         me.ds_movimento,
         me.cd_usuario,
         me.qt_anterior,
         me.qt_movimento,
         me.qt_posterior
    from movimento_estoque       me,
         local_estoque           le,
         produto                 p
   where me.cd_produto = p.cd_produto
     and me.cd_local   = le.cd_local
  order by me.nr_sequencia
   
