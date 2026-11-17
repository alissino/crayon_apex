create or replace trigger trg_bi_orcamento_produto
  before insert
  on orcamento_produto 
  for each row
declare
  -- local variables here
begin
  if :new.nr_sequencia is null then
    :new.nr_sequencia := s_orcamento_produto.nextval;
  end if;
end trg_bi_orcamento_produto;
/
