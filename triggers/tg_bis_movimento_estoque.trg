create or replace trigger tg_bis_movimento_estoque
  before insert
  on movimento_estoque
declare
  aux_callstack varchar2(4000);
begin
  aux_callstack := dbms_utility.format_call_stack;
  
  if not nvl(instr(aux_callstack, 'K_ESTOQUE.P_SALVAR_MOV'), 0) > 0 then
    p_log_sistema('Erro ao manipular a tabela movimento_estoque');
    p_mostra_erro('Manipulações na tabela movimento_estoque não são permitidas!');
  end if;
  
end tg_bis_movimento_estoque;
/
