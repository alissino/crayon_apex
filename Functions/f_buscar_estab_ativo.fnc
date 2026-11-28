create or replace function f_buscar_estab_ativo
return empresa_estabelecimento.cd_estab%type
is
begin
  if k_empresa.f_buscar_estab_ativo is null then
    if k_processo.f_buscar_ativo is not null then
      return k_processo.f_buscar_estab_prcsso(k_processo.f_buscar_ativo);
    end if;
  end if;
  
  return k_empresa.f_buscar_estab_ativo;
end f_buscar_estab_ativo;
/
