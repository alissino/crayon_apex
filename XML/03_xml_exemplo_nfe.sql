-- =====================================================================
-- Exemplo ILUSTRATIVO de layout NF-e 4.00 (subconjunto, Simples Nacional).
-- Os dados vêm de "select ... from dual" para rodar sem nenhuma tabela sua:
-- troque os SQLs pelas suas tabelas (nota, itens, emitente, destinatário).
-- Valide o resultado contra o XSD oficial antes de usar em produção.
-- =====================================================================

-- limpa o layout 1 para poder reexecutar o script
delete from xml_grupo_item where cd_grupo in (select cd_grupo from xml_grupo where cd_layout = 1);
delete from xml_grupo where cd_layout = 1;
delete from xml_layout where cd_layout = 1;

declare
  c_layout constant number := 1;
  v_item   number := 0;
  v_sql    clob;

  procedure grp(p_cd number, p_pai number, p_ord number, p_tag varchar2,
                p_rep varchar2 default 'N', p_sql clob default null) is
  begin
    insert into xml_grupo (cd_grupo, cd_layout, cd_grupo_pai, nr_ordem, ds_tag, dm_repetir, ds_sql)
    values (p_cd, c_layout, p_pai, p_ord, p_tag, p_rep, p_sql);
  end;

  procedure itm(p_grupo number, p_ord number, p_tag varchar2, p_origem varchar2, p_fonte varchar2,
                p_tipo varchar2 default 'TXT', p_dec number default null,
                p_attr varchar2 default 'N', p_obr varchar2 default 'S',
                p_tam_min number default null, p_num varchar2 default 'N') is
  begin
    v_item := v_item + 1;
    insert into xml_grupo_item (cd_item, cd_grupo, nr_ordem, ds_tag, dm_origem, ds_fonte,
                                dm_tipo_dado, nr_decimais, dm_atributo, dm_obrigatorio,
                                nr_tam_min, dm_somente_numeros)
    values (v_item, p_grupo, p_ord, p_tag, p_origem, p_fonte,
            p_tipo, p_dec, p_attr, p_obr, p_tam_min, p_num);
  end;
begin
  -- ---------------------------------------------------------------
  -- SQL mãe: tudo o que é "cabeçalho" da nota. Suas colunas viram
  -- binds (:COLUNA) para os SQLs dos grupos filhos e itens.
  -- ---------------------------------------------------------------
  v_sql := q'[
select x.*,
       'NFe' || x.chave43 || pkg_xml_gerador.dv_nfe(x.chave43) as id_nfe,
       pkg_xml_gerador.dv_nfe(x.chave43)                        as c_dv
  from (select 35 as c_uf, 12345678 as c_nf, 'VENDA DE MERCADORIA' as nat_op,
               '55' as modelo, 1 as serie, 1001 as n_nf, sysdate as dh_emi,
               1 as tp_nf, 1 as id_dest, 3550308 as c_mun_fg, 1 as tp_imp, 1 as tp_emis,
               2 as tp_amb, 1 as fin_nfe, 1 as ind_final, 1 as ind_pres, 0 as proc_emi,
               'EXEMPLO 1.0' as ver_proc,
               '11222333000181' as emit_cnpj, 'EMPRESA EXEMPLO LTDA' as emit_xnome,
               'EXEMPLO' as emit_xfant, 'RUA EXEMPLO' as emit_xlgr, '100' as emit_nro,
               'CENTRO' as emit_xbairro, 3550308 as emit_cmun, 'SAO PAULO' as emit_xmun,
               'SP' as emit_uf, '01001-000' as emit_cep, '(11) 3333-4444' as emit_fone,
               '110042490114' as emit_ie, 1 as emit_crt,
               '99999999000191' as dest_cnpj, 'CLIENTE EXEMPLO LTDA' as dest_xnome,
               'AVENIDA TESTE' as dest_xlgr, '200' as dest_nro, 'JARDIM' as dest_xbairro,
               3550308 as dest_cmun, 'SAO PAULO' as dest_xmun, 'SP' as dest_uf,
               '01310-100' as dest_cep, 9 as dest_ind_ie,
               50 as v_prod_tot, 50 as v_nf,
               lpad(35, 2, '0') || to_char(sysdate, 'YYMM') || '11222333000181' || '55' ||
               lpad(1, 3, '0') || lpad(1001, 9, '0') || '1' || lpad(12345678, 8, '0') as chave43
          from dual) x]';

  insert into xml_layout (cd_layout, ds_layout, ds_versao, dm_indentar, ds_sql)
  values (c_layout, 'NF-e 4.00 - exemplo ilustrativo', '4.00',
          'S',   -- 'S' só para facilitar a leitura; para a NF-e real use 'N' (sem espaços entre tags)
          v_sql);

  -- ---------------------------------------------------------------
  -- Grupos (árvore)
  -- ---------------------------------------------------------------
  grp( 1, null, 1, 'NFe');
  grp( 2,    1, 1, 'infNFe');
  grp( 3,    2, 1, 'ide');
  grp( 4,    2, 2, 'emit');
  grp( 5,    4, 4, 'enderEmit');
  grp( 6,    2, 3, 'dest');
  grp( 7,    6, 3, 'enderDest');

  -- itens da nota: um <det> por linha deste SQL
  v_sql := q'[
select 1 as n_item, 'P001' as cprod, 'PRODUTO TESTE UM' as xprod, '12345678' as ncm,
       '5102' as cfop, 'UN' as ucom, 2 as qcom, 10 as vuncom, 20 as vprod from dual
union all
select 2, 'P002', 'PRODUTO TESTE DOIS', '87654321', '5102', 'UN', 1, 30, 30 from dual
order by 1]';
  grp( 8,    2, 4, 'det', 'S', v_sql);
  grp( 9,    8, 1, 'prod');
  grp(10,    8, 2, 'imposto');
  grp(11,   10, 1, 'ICMS');
  grp(12,   11, 1, 'ICMSSN102');
  grp(13,   10, 2, 'PIS');
  grp(14,   13, 1, 'PISNT');
  grp(15,   10, 3, 'COFINS');
  grp(16,   15, 1, 'COFINSNT');
  grp(17,    2, 5, 'total');
  grp(18,   17, 1, 'ICMSTot');
  grp(19,    2, 6, 'transp');
  grp(20,    2, 7, 'pag');
  grp(21,   20, 1, 'detPag');

  -- ---------------------------------------------------------------
  -- Itens: (grupo, ordem, tag, origem, fonte, tipo, decimais, atributo, obrigatório, tam_min, só números)
  -- ---------------------------------------------------------------
  -- atributos do elemento raiz e do infNFe
  itm( 1, 1, 'xmlns',  'FIX', 'http://www.portalfiscal.inf.br/nfe', p_attr => 'S');
  itm( 2, 1, 'Id',     'COL', 'ID_NFE',                             p_attr => 'S');
  itm( 2, 2, 'versao', 'FIX', '4.00',                               p_attr => 'S');

  -- ide
  itm( 3,  1, 'cUF',      'COL', 'C_UF');
  itm( 3,  2, 'cNF',      'COL', 'C_NF', p_tam_min => 8);
  itm( 3,  3, 'natOp',    'COL', 'NAT_OP');
  itm( 3,  4, 'mod',      'COL', 'MODELO');
  itm( 3,  5, 'serie',    'COL', 'SERIE');
  itm( 3,  6, 'nNF',      'COL', 'N_NF');
  itm( 3,  7, 'dhEmi',    'COL', 'DH_EMI', p_tipo => 'DTH');
  itm( 3,  8, 'tpNF',     'COL', 'TP_NF');
  itm( 3,  9, 'idDest',   'COL', 'ID_DEST');
  itm( 3, 10, 'cMunFG',   'COL', 'C_MUN_FG');
  itm( 3, 11, 'tpImp',    'COL', 'TP_IMP');
  itm( 3, 12, 'tpEmis',   'COL', 'TP_EMIS');
  itm( 3, 13, 'cDV',      'COL', 'C_DV');
  itm( 3, 14, 'tpAmb',    'COL', 'TP_AMB');
  itm( 3, 15, 'finNFe',   'COL', 'FIN_NFE');
  itm( 3, 16, 'indFinal', 'COL', 'IND_FINAL');
  itm( 3, 17, 'indPres',  'COL', 'IND_PRES');
  itm( 3, 18, 'procEmi',  'COL', 'PROC_EMI');
  itm( 3, 19, 'verProc',  'COL', 'VER_PROC');

  -- emit (o grupo enderEmit, ordem 4, fica entre xFant e IE)
  itm( 4, 1, 'CNPJ',  'COL', 'EMIT_CNPJ', p_num => 'S');
  itm( 4, 2, 'xNome', 'COL', 'EMIT_XNOME');
  itm( 4, 3, 'xFant', 'COL', 'EMIT_XFANT', p_obr => 'N');
  itm( 4, 5, 'IE',    'COL', 'EMIT_IE');
  itm( 4, 6, 'CRT',   'COL', 'EMIT_CRT');
  itm( 5, 1, 'xLgr',    'COL', 'EMIT_XLGR');
  itm( 5, 2, 'nro',     'COL', 'EMIT_NRO');
  itm( 5, 3, 'xBairro', 'COL', 'EMIT_XBAIRRO');
  itm( 5, 4, 'cMun',    'COL', 'EMIT_CMUN');
  itm( 5, 5, 'xMun',    'COL', 'EMIT_XMUN');
  itm( 5, 6, 'UF',      'COL', 'EMIT_UF');
  itm( 5, 7, 'CEP',     'COL', 'EMIT_CEP', p_num => 'S');
  itm( 5, 8, 'cPais',   'FIX', '1058');
  itm( 5, 9, 'xPais',   'FIX', 'BRASIL');
  itm( 5,10, 'fone',    'COL', 'EMIT_FONE', p_obr => 'N', p_num => 'S');

  -- dest
  itm( 6, 1, 'CNPJ',     'COL', 'DEST_CNPJ', p_num => 'S');
  itm( 6, 2, 'xNome',    'COL', 'DEST_XNOME');
  itm( 6, 4, 'indIEDest','COL', 'DEST_IND_IE');
  itm( 7, 1, 'xLgr',    'COL', 'DEST_XLGR');
  itm( 7, 2, 'nro',     'COL', 'DEST_NRO');
  itm( 7, 3, 'xBairro', 'COL', 'DEST_XBAIRRO');
  itm( 7, 4, 'cMun',    'COL', 'DEST_CMUN');
  itm( 7, 5, 'xMun',    'COL', 'DEST_XMUN');
  itm( 7, 6, 'UF',      'COL', 'DEST_UF');
  itm( 7, 7, 'CEP',     'COL', 'DEST_CEP', p_num => 'S');
  itm( 7, 8, 'cPais',   'FIX', '1058');
  itm( 7, 9, 'xPais',   'FIX', 'BRASIL');

  -- det (repete por linha do SQL do grupo 8)
  itm( 8, 1, 'nItem', 'COL', 'N_ITEM', p_attr => 'S');
  itm( 9, 1, 'cProd',    'COL', 'CPROD');
  itm( 9, 2, 'cEAN',     'FIX', 'SEM GTIN');
  itm( 9, 3, 'xProd',    'COL', 'XPROD');
  itm( 9, 4, 'NCM',      'COL', 'NCM');
  itm( 9, 5, 'CFOP',     'COL', 'CFOP');
  itm( 9, 6, 'uCom',     'COL', 'UCOM');
  itm( 9, 7, 'qCom',     'COL', 'QCOM',   p_tipo => 'NUM', p_dec => 4);
  itm( 9, 8, 'vUnCom',   'COL', 'VUNCOM', p_tipo => 'NUM', p_dec => 10);
  itm( 9, 9, 'vProd',    'COL', 'VPROD',  p_tipo => 'NUM', p_dec => 2);
  itm( 9,10, 'cEANTrib', 'FIX', 'SEM GTIN');
  itm( 9,11, 'uTrib',    'COL', 'UCOM');
  itm( 9,12, 'qTrib',    'COL', 'QCOM',   p_tipo => 'NUM', p_dec => 4);
  itm( 9,13, 'vUnTrib',  'COL', 'VUNCOM', p_tipo => 'NUM', p_dec => 10);
  itm( 9,14, 'indTot',   'FIX', '1');
  itm(12, 1, 'orig',  'FIX', '0');
  itm(12, 2, 'CSOSN', 'FIX', '102');
  itm(14, 1, 'CST',   'FIX', '07');
  itm(16, 1, 'CST',   'FIX', '07');

  -- total
  itm(18, 1, 'vBC',      'FIX', '0.00');
  itm(18, 2, 'vICMS',    'FIX', '0.00');
  itm(18, 3, 'vICMSDeson','FIX','0.00');
  itm(18, 4, 'vFCP',     'FIX', '0.00');
  itm(18, 5, 'vBCST',    'FIX', '0.00');
  itm(18, 6, 'vST',      'FIX', '0.00');
  itm(18, 7, 'vFCPST',   'FIX', '0.00');
  itm(18, 8, 'vFCPSTRet','FIX', '0.00');
  itm(18, 9, 'vProd',    'COL', 'V_PROD_TOT', p_tipo => 'NUM', p_dec => 2);
  itm(18,10, 'vFrete',   'FIX', '0.00');
  itm(18,11, 'vSeg',     'FIX', '0.00');
  itm(18,12, 'vDesc',    'FIX', '0.00');
  itm(18,13, 'vII',      'FIX', '0.00');
  itm(18,14, 'vIPI',     'FIX', '0.00');
  itm(18,15, 'vIPIDevol','FIX', '0.00');
  itm(18,16, 'vPIS',     'FIX', '0.00');
  itm(18,17, 'vCOFINS',  'FIX', '0.00');
  itm(18,18, 'vOutro',   'FIX', '0.00');
  itm(18,19, 'vNF',      'COL', 'V_NF', p_tipo => 'NUM', p_dec => 2);

  -- transporte e pagamento
  itm(19, 1, 'modFrete', 'FIX', '9');
  itm(21, 1, 'tPag',     'FIX', '01');
  itm(21, 2, 'vPag',     'COL', 'V_NF', p_tipo => 'NUM', p_dec => 2);

  commit;
end;
/

-- ---------------------------------------------------------------------
-- Teste: gera o XML, valida se está bem formado e imprime
-- ---------------------------------------------------------------------
declare
  v_xml clob;
  v_x   xmltype;
begin
  v_xml := pkg_xml_gerador.gerar_xml(1);   -- ou gerar_xml(1, 'CD_NOTA', '123') para passar parâmetros
  v_x   := xmltype(v_xml);                 -- levanta erro se não for um XML bem formado
  dbms_output.put_line(dbms_lob.substr(v_xml, 32000, 1));
end;
/
