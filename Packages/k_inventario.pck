create or replace package k_inventario is

  procedure p_salvar_invent(prm_nr_sequencia in out inventario.nr_sequencia%type,
                            prm_ds_descricao in inventario.ds_descricao%type,
                            prm_cd_usuario   in inventario.cd_usuario%type,
                            prm_cd_estab     in inventario.cd_estab%type,
                            prm_cd_local     in inventario.cd_local%type);
                            
  procedure p_liberar(prm_nr_sequencia inventario.nr_sequencia%type);
  
  procedure p_concluir(prm_nr_sequencia inventario.nr_sequencia%type);

end k_inventario;
/
create or replace package body k_inventario is

  procedure p_salvar_invent(prm_nr_sequencia in out inventario.nr_sequencia%type,
                            prm_ds_descricao in inventario.ds_descricao%type,
                            prm_cd_usuario   in inventario.cd_usuario%type,
                            prm_cd_estab     in inventario.cd_estab%type,
                            prm_cd_local     in inventario.cd_local%type)
    is
    begin
      if prm_nr_sequencia is null then
        insert
          into inventario
              (ds_descricao,
               dt_criacao,
               dm_status,
               cd_usuario,
               cd_estab,
               cd_local)
        values(prm_ds_descricao,
               sysdate,
               k_dominio.f_val_padrao('inventario', 'dm_status'),
               prm_cd_usuario,
               prm_cd_estab,
               prm_cd_local)
        returning nr_sequencia
             into prm_nr_sequencia;
      else
        update inventario i
           set i.ds_descricao   = prm_ds_descricao,
               i.dt_atualizacao = sysdate,
               i.cd_usuario     = prm_cd_usuario,
               i.cd_estab       = prm_cd_estab,
               i.cd_local       = prm_cd_local
         where i.nr_sequencia = prm_nr_sequencia;
      end if;
    end p_salvar_invent;
                            
  procedure p_liberar(prm_nr_sequencia inventario.nr_sequencia%type)
    is
    begin
      update inventario i
         set i.dm_status      = 'L',
             i.dt_atualizacao = sysdate
       where i.nr_sequencia   = prm_nr_sequencia;
    end p_liberar;
  
  procedure p_concluir(prm_nr_sequencia inventario.nr_sequencia%type)
    is
    begin
      null;
    end p_concluir;
  
  
end k_inventario;
/
