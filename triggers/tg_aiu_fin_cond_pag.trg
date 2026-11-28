create or replace trigger tg_aiu_fin_cond_pag
  after insert or update
  on fin_condicao_pagamento
  for each row
declare
  aux_nr_dias       number := 30;
  aux_nr_dias_total number := 0;
  aux_nr_perc_total number := 0;
  aux_nr_perc       number := 0;
begin

  if updating then
    if :new.qt_parcelas = :old.qt_parcelas then
      return;
    end if;
  end if;  

  delete
    from fin_condicao_pagamento_parcela p
   where p.cd_condicao_pagamento = :new.cd_condicao_pagamento;
  
  for aux_nr_par in 1 .. :new.qt_parcelas loop
    if aux_nr_par = :new.qt_parcelas then
      aux_nr_perc := round(100 - aux_nr_perc_total, 2);
    else
      aux_nr_perc := round(100 / :new.qt_parcelas, 2);
    end if;
    
    aux_nr_dias_total := aux_nr_dias_total + aux_nr_dias;
    aux_nr_perc_total := aux_nr_perc_total + aux_nr_perc;
    
    insert
      into fin_condicao_pagamento_parcela
          (cd_condicao_pagamento,
           nr_parcela,
           nr_dias,
           pc_valor)
    values(:new.cd_condicao_pagamento,
           aux_nr_par,
           aux_nr_dias_total,
           aux_nr_perc);
    
  end loop;
exception
  when others then
    p_log_sistema(dbms_utility.format_error_backtrace);
    raise;
  
end tg_aiu_fin_cond_pag;
/
