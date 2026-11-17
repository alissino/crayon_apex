-- =====================================================================
-- Gerador dinâmico de XML - tabelas de metadados
--   xml_layout      : cabeçalho do layout (parâmetros gerais, SQL mãe, procedure)
--   xml_grupo       : grupos (elementos que contêm outros elementos), em árvore
--   xml_grupo_item  : itens (elementos folha com valor) e atributos do grupo
-- =====================================================================

create table xml_layout (
  cd_layout        number(10)     not null,
  ds_layout        varchar2(200)  not null,
  ds_versao        varchar2(20),                          -- só informativo (ex.: 4.00)
  ds_encoding      varchar2(20)   default 'UTF-8' not null,
  dm_declaracao    varchar2(1)    default 'N' not null,   -- S/N gera <?xml version=... ?>
  dm_indentar      varchar2(1)    default 'N' not null,   -- S/N quebra de linha + recuo (NF-e = N)
  ds_fuso_horario  varchar2(6)    default '-03:00' not null, -- sufixo dos itens DTH
  ds_procedure     varchar2(4000),                        -- opcional: ex. pkg_nfe.prepara(:CD_NOTA)
  ds_sql           clob,                                  -- opcional: SQL mãe (1ª linha vira contexto)
  constraint pk_xml_layout       primary key (cd_layout),
  constraint ck_xml_layout_decl  check (dm_declaracao in ('S','N')),
  constraint ck_xml_layout_ind   check (dm_indentar   in ('S','N'))
);

create table xml_grupo (
  cd_grupo         number(10)     not null,
  cd_layout        number(10)     not null,
  cd_grupo_pai     number(10),                            -- null = elemento raiz (só um por layout)
  nr_ordem         number(5)      default 1 not null,     -- ordem entre itens e subgrupos do mesmo pai
  ds_tag           varchar2(100)  not null,
  ds_descricao     varchar2(200),
  dm_repetir       varchar2(1)    default 'N' not null,   -- S = um elemento por linha do SQL; N = só a 1ª
  dm_gera_vazio    varchar2(1)    default 'N' not null,   -- S = gera <tag/> mesmo sem conteúdo
  ds_condicao      varchar2(4000),                        -- expressão SQL booleana (ex.: :VL_DESC > 0)
  ds_sql           clob,                                  -- opcional; sem SQL o grupo sai 1 vez
  constraint pk_xml_grupo        primary key (cd_grupo),
  constraint fk_xml_grupo_layout foreign key (cd_layout)    references xml_layout (cd_layout),
  constraint fk_xml_grupo_pai    foreign key (cd_grupo_pai) references xml_grupo (cd_grupo),
  constraint ck_xml_grupo_rep    check (dm_repetir    in ('S','N')),
  constraint ck_xml_grupo_vazio  check (dm_gera_vazio in ('S','N'))
);

-- garante um único elemento raiz por layout
create unique index uk_xml_grupo_raiz
  on xml_grupo (case when cd_grupo_pai is null then cd_layout end);
create index ix_xml_grupo_layout on xml_grupo (cd_layout);
create index ix_xml_grupo_pai    on xml_grupo (cd_grupo_pai);

create table xml_grupo_item (
  cd_item             number(10)     not null,
  cd_grupo            number(10)     not null,
  nr_ordem            number(5)      default 1 not null,
  ds_tag              varchar2(100)  not null,            -- nome do elemento (ou do atributo)
  ds_descricao        varchar2(200),
  dm_origem           varchar2(3)    not null,            -- COL=coluna do contexto, FIX=valor fixo, SQL=ds_sql
  ds_fonte            varchar2(4000),                     -- nome da coluna (COL) ou texto fixo (FIX)
  ds_sql              varchar2(4000),                     -- origem SQL: 1ª coluna da 1ª linha
  dm_atributo         varchar2(1)    default 'N' not null,-- S = vira atributo do grupo pai
  dm_obrigatorio      varchar2(1)    default 'N' not null,-- S = erro se nulo; N = omite a tag se nulo
  dm_tipo_dado        varchar2(3)    default 'TXT' not null, -- TXT, NUM, DAT, DTH, HOR
  nr_decimais         number(2),                          -- NUM: casas decimais fixas (ponto decimal)
  nr_tam_min          number(5),                          -- completa com zeros à esquerda
  nr_tam_max          number(5),                          -- trunca o texto
  dm_somente_numeros  varchar2(1)    default 'N' not null,-- S = remove tudo que não for dígito (CNPJ, CEP...)
  dm_remove_acentos   varchar2(1)    default 'N' not null,
  ds_valor_padrao     varchar2(4000),                     -- usado quando o valor vier nulo
  ds_condicao         varchar2(4000),                     -- expressão SQL booleana; falsa = não gera
  constraint pk_xml_grupo_item   primary key (cd_item),
  constraint fk_xml_item_grupo   foreign key (cd_grupo) references xml_grupo (cd_grupo),
  constraint ck_xml_item_origem  check (dm_origem in ('COL','FIX','SQL')),
  constraint ck_xml_item_fonte   check ((dm_origem = 'SQL' and ds_sql   is not null)
                                     or (dm_origem <> 'SQL' and ds_fonte is not null)),
  constraint ck_xml_item_attr    check (dm_atributo        in ('S','N')),
  constraint ck_xml_item_obrig   check (dm_obrigatorio     in ('S','N')),
  constraint ck_xml_item_tipo    check (dm_tipo_dado       in ('TXT','NUM','DAT','DTH','HOR')),
  constraint ck_xml_item_somnum  check (dm_somente_numeros in ('S','N')),
  constraint ck_xml_item_acento  check (dm_remove_acentos  in ('S','N'))
);

create index ix_xml_item_grupo on xml_grupo_item (cd_grupo);

comment on table  xml_layout        is 'Layouts de XML (cabeçalho)';
comment on table  xml_grupo         is 'Grupos/elementos do layout, em árvore (cd_grupo_pai)';
comment on table  xml_grupo_item    is 'Itens (elementos folha) e atributos de cada grupo';
comment on column xml_grupo.ds_sql  is 'Binds :COLUNA usam colunas do SQL mãe e dos SQLs dos grupos ancestrais; XML_NR_LINHA = nº da linha do grupo';
comment on column xml_grupo.nr_ordem is 'Ordem compartilhada entre itens e subgrupos do mesmo grupo pai';
