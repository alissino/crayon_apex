create or replace function f_buscar_usuario_ativo
  return k_usuario.typ_usuario
is
begin
  if k_processo.f_buscar_ativo is not null then
    return k_processo.f_buscar_usuario_prcsso(k_processo.f_buscar_ativo);
  end if;
  return k_usuario.f_ativo;
end f_buscar_usuario_ativo;
/
