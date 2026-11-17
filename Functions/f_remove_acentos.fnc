create or replace function f_remove_acentos(prm_ds_texto varchar2) 
  return varchar2
is
  aux_ds_acentos constant varchar2(120) := 'ÁÇÉÍÓÚÀÈÌÒÙÂÊÎÔÛÃÕËÜÏÖÑİáçéíóúàèìòùâêîôûãõëüïöñıÿ';
  aux_ds_letras  constant varchar2(120) := 'ACEIOUAEIOUAEIOUAOEUIONYaceiouaeiouaeiouaoeuionyy';
begin
  return translate(prm_ds_texto, aux_ds_acentos, aux_ds_letras);
end f_remove_acentos;
/
