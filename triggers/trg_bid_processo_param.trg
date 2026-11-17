create or replace trigger trg_bid_processo_param
  after insert
  on processo_param 
  for each row
declare
begin
  for pag in (select rp.nr_sequencia
                from relatorio_pagina rp,
                     relatorio        r
               where r.cd_relatorio = rp.cd_relatorio
                 and r.cd_processo  = :new.cd_prcsso)
  loop
    insert
      into relatorio_pagina_param
          (nr_seq_relat_pag,
           cd_processo,
           nr_seq_prcsso_prm,
           ds_val_padrao,
           cd_item_apex)
    values(pag.nr_sequencia,
           :new.cd_prcsso,
           :new.nr_sequencia,
           null,
           null);
  end loop;
end trg_aid_processo_param;
/
