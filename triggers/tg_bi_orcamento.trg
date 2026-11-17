create or replace trigger tg_bi_orcamento
  before insert
  on ORCAMENTO 
  for each row
declare
  -- local variables here
begin
  if :new.cd_orcamento is null then
    :new.cd_orcamento := s_orcamento.nextval;
  end if;
end tg_bi_orcamento;
/
