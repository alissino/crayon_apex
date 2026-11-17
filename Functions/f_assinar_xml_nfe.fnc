create or replace function f_assinar_xml_nfe (prm_ds_xml   in blob,
                                              prm_bl_cert  in blob,
                                              prm_ds_senha in varchar2
) return blob as 
language java name 'NFeSigner.assinarNFe(oracle.sql.BLOB, oracle.sql.BLOB, java.lang.String) return oracle.sql.BLOB';
/
