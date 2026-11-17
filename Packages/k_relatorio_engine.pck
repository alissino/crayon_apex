create or replace package k_relatorio_engine is

  procedure p_gerar_relatorio(prm_cd_relatorio relatorio.cd_relatorio%type,
                              prm_vt_params    k_relatorio.typ_vt_params,
                              prm_cd_dir       varchar2,
                              prm_ds_arquivo   varchar2);
  
end k_relatorio_engine;
/
create or replace package body k_relatorio_engine is

  aux_vt_params k_relatorio.typ_vt_params;  
  
  
  /* Tipos de campos */
  
  procedure p_texto(prm_texto       varchar2,
                    prm_largura     number,
                    prm_altura      number,
                    prm_pos_x       number,
                    prm_pos_y       number,
                    prm_fonte       varchar2,
                    prm_tam_fonte   number,
                    prm_tip_fonte   varchar2 default null,
                    prm_alinhamento varchar2 default 'L',
                    prm_cor_fonte   varchar2 default '#000000',
                    prm_preencher   varchar2 default 0,
                    prm_cor_fundo   varchar2 default '#FFFFFF',
                    prm_bordas      varchar2 default 0)
    is
    begin
      pl_fpdf.setfillcolor(f_cor_hex_rgb(prm_cor_fundo, 'r'), 
                           f_cor_hex_rgb(prm_cor_fundo, 'g'), 
                           f_cor_hex_rgb(prm_cor_fundo, 'b'));
      pl_fpdf.settextcolor(f_cor_hex_rgb(prm_cor_fonte, 'r'), 
                           f_cor_hex_rgb(prm_cor_fonte, 'g'), 
                           f_cor_hex_rgb(prm_cor_fonte, 'b'));
      pl_fpdf.setfont(prm_fonte, prm_tip_fonte, prm_tam_fonte);
      pl_fpdf.setxy(prm_pos_x, prm_pos_y);
      pl_fpdf.cell(pw      => prm_largura,
                   ph      => prm_altura,
                   ptxt    => f_remove_acentos(prm_texto),
                   pborder => prm_bordas,
                   palign  => prm_alinhamento,
                   pfill   => prm_preencher);
    end;
  
  
  /* Geração das seções */
  /* Cabeçalho */
  procedure p_secao_c(prm_cd_secao relatorio_secao.cd_rel_secao%type)
    is
    begin
      null;
    end;
  
  /* Rodapé */
  procedure p_secao_r(prm_cd_secao relatorio_secao.cd_rel_secao%type)
    is
    begin
      null;
    end;
  
  /* Lista */
  procedure p_secao_l(prm_cd_secao relatorio_secao.cd_rel_secao%type)
    is
    begin
      null;
    end;
  
  /* Detalhe */
  procedure p_secao_d(prm_cd_secao relatorio_secao.cd_rel_secao%type)
    is
    begin
      null;
    end;
  
  /* Inicializa a biblioteca */
  procedure p_iniciar(prm_cd_relat relatorio.cd_relatorio%type)
    is
      aux_dm_orient relatorio.dm_orientacao%type;
      aux_dm_unid   relatorio.dm_unid_medida%type;
      aux_dm_pagina relatorio.dm_pagina%type;
      aux_ds_titulo relatorio.ds_nome%type;
      
    begin
      select r.dm_orientacao,
             r.dm_unid_medida,
             r.dm_pagina,
             r.ds_nome
        into aux_dm_orient,
             aux_dm_unid,
             aux_dm_pagina,
             aux_ds_titulo
        from relatorio r
       where r.cd_relatorio = prm_cd_relat;
      
      
      pl_fpdf.init(p_orientation => aux_dm_orient,
                   p_unit        => aux_dm_unid,
                   p_format      => aux_dm_pagina);
      pl_fpdf.setutf8enabled(true);
      pl_fpdf.setcreator('Crayon (PL/SQL, PL_FPDF)');
      pl_fpdf.addpage;
    end p_iniciar;
  
  /* Executa as seções */
  procedure p_exec_secoes(prm_cd_relat relatorio.cd_relatorio%type)
    is
      
    begin
      for aux_secao in (select rs.cd_rel_secao,
                               rs.dm_tipo
                          from relatorio_secao rs
                         where rs.cd_relatorio = prm_cd_relat)
      loop
        if aux_secao.dm_tipo = 'C' then /*Cabeçalho*/
          p_secao_c(aux_secao.cd_rel_secao);
        elsif aux_secao.dm_tipo = 'R' then /*Rodapé*/
          p_secao_r(aux_secao.cd_rel_secao);
        elsif aux_secao.dm_tipo = 'L' then /*Lista*/
          p_secao_l(aux_secao.cd_rel_secao);
        elsif aux_secao.dm_tipo = 'D' then /*Detalhe*/
          p_secao_d(aux_secao.cd_rel_secao);
        end if;
      end loop;
    end;
  
  /* Salva o PDF e reseta a biblioteca */
  procedure p_finalizar(prm_cd_dir     varchar2,
                        prm_ds_arquivo varchar2)
    is
    begin
      pl_fpdf.outputfile(prm_ds_arquivo, prm_cd_dir);
      pl_fpdf.reset;
    end;
  
  /* Gerar o PDF */
  procedure p_gerar_relatorio(prm_cd_relatorio relatorio.cd_relatorio%type,
                              prm_vt_params    k_relatorio.typ_vt_params,
                              prm_cd_dir       varchar2,
                              prm_ds_arquivo   varchar2)
    is
    begin
      aux_vt_params := prm_vt_params;
      
      p_iniciar(prm_cd_relatorio);
      
      p_exec_secoes(prm_cd_relatorio);
      
      p_finalizar(prm_cd_dir, prm_ds_arquivo);
    end;
    

end k_relatorio_engine;
/
