create or replace view v_empresa as
  select e.cd_empresa,
         e.cd_pessoa,
         e.dt_cadastro,
         e.dm_situacao,
         p.ds_nome,
         p.ds_fantasia
    from empresa e,
         pessoa  p
   where e.cd_pessoa = p.cd_pessoa
   
