create or replace procedure p_abrir_pdf(prm_ds_diretorio varchar2,
                                        prm_ds_arquivo   varchar2)
  is
    aux_bf_arquivo bfile;
    aux_bl_pdf     blob;
    aux_nr_tamanho number;
  begin
    -- segurança: aceita só nome simples, sem caminho
    if prm_ds_arquivo is null
       or instr(prm_ds_arquivo, '/') > 0
       or instr(prm_ds_arquivo, '\') > 0
       or instr(prm_ds_arquivo, '..') > 0 then
      raise_application_error(-20001, 'Nome de arquivo inválido');
    end if;

    aux_bf_arquivo := bfilename(prm_ds_diretorio, prm_ds_arquivo);
    dbms_lob.open(aux_bf_arquivo, dbms_lob.lob_readonly);
    aux_nr_tamanho := dbms_lob.getlength(aux_bf_arquivo);

    dbms_lob.createtemporary(aux_bl_pdf, true);
    dbms_lob.loadfromfile(aux_bl_pdf, aux_bf_arquivo, aux_nr_tamanho);
    dbms_lob.close(aux_bf_arquivo);

    owa_util.mime_header('application/pdf', false);
    htp.p('Content-Length: ' || aux_nr_tamanho);
    htp.p('Content-Disposition: inline; filename="' || prm_ds_arquivo || '"');
    owa_util.http_header_close;

    wpg_docload.download_file(aux_bl_pdf);
    dbms_lob.freetemporary(aux_bl_pdf);
    apex_application.stop_apex_engine;
  exception
    when apex_application.e_stop_apex_engine then
      raise;
    when others then
      if dbms_lob.fileisopen(aux_bf_arquivo) = 1 then
        dbms_lob.close(aux_bf_arquivo);
      end if;
      raise;
end p_abrir_pdf;
/
