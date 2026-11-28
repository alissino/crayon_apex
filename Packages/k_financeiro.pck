CREATE OR REPLACE PACKAGE k_financeiro AS

  ------------------------------------------------------------------
  -- CONSTANTES
  ------------------------------------------------------------------
  -- tipo do título
  cns_dm_tipo_pagar          CONSTANT VARCHAR2(1) := 'P';
  cns_dm_tipo_receber        CONSTANT VARCHAR2(1) := 'R';
  -- situação do título
  cns_dm_sit_aberto          CONSTANT VARCHAR2(1) := 'A';
  cns_dm_sit_parcial         CONSTANT VARCHAR2(1) := 'P';
  cns_dm_sit_quitado         CONSTANT VARCHAR2(1) := 'Q';
  cns_dm_sit_cancelado       CONSTANT VARCHAR2(1) := 'C';
  cns_dm_sit_unificado       CONSTANT VARCHAR2(1) := 'N';
  -- situação de baixa, transferência e unificação
  cns_dm_efetivada           CONSTANT VARCHAR2(1) := 'E';
  cns_dm_estornada           CONSTANT VARCHAR2(1) := 'S';
  -- S/N
  cns_dm_sim                 CONSTANT VARCHAR2(1) := 'S';
  cns_dm_nao                 CONSTANT VARCHAR2(1) := 'N';
  -- movimento
  cns_dm_mov_entrada         CONSTANT VARCHAR2(1) := 'E';
  cns_dm_mov_saida           CONSTANT VARCHAR2(1) := 'S';
  -- origem
  cns_dm_origem_manual       CONSTANT VARCHAR2(3) := 'MAN';
  cns_dm_origem_unificacao   CONSTANT VARCHAR2(3) := 'UNI';
  cns_dm_origem_baixa        CONSTANT VARCHAR2(3) := 'BXA';
  cns_dm_origem_transf       CONSTANT VARCHAR2(3) := 'TRF';
  -- diversos
  cns_nr_dias_mes            CONSTANT NUMBER      := 30;  -- base para juros pro rata dia
  cns_nr_min_titulos_unif    CONSTANT NUMBER      := 1;   -- mínimo de títulos numa unificação
  -- códigos de erro
  cns_nr_erro_param          CONSTANT NUMBER      := -20100;
  cns_nr_erro_titulo         CONSTANT NUMBER      := -20101;
  cns_nr_erro_baixa          CONSTANT NUMBER      := -20102;
  cns_nr_erro_unificacao     CONSTANT NUMBER      := -20103;
  cns_nr_erro_conta          CONSTANT NUMBER      := -20104;
  cns_nr_erro_conciliacao    CONSTANT NUMBER      := -20105;
  cns_nr_erro_transferencia  CONSTANT NUMBER      := -20106;

  ------------------------------------------------------------------
  -- TIPOS
  ------------------------------------------------------------------
  TYPE typ_rc_parcela IS RECORD (
    nr_parcela     NUMBER,
    dt_vencimento  DATE,
    vl_parcela     NUMBER
  );
  TYPE typ_vt_parcela   IS TABLE OF typ_rc_parcela INDEX BY PLS_INTEGER;

  TYPE typ_rc_encargos IS RECORD (
    vl_juros       NUMBER,
    vl_multa       NUMBER
  );

  TYPE typ_vt_cd_titulo IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

  ------------------------------------------------------------------
  -- FUNCTIONS
  ------------------------------------------------------------------

  -- Saldo em aberto do título
  FUNCTION f_busca_saldo_titulo (
    prm_cd_titulo       IN NUMBER
  ) RETURN NUMBER;

  -- Dias de atraso na data de referência (0 se quitado, cancelado ou a vencer)
  FUNCTION f_dias_atraso (
    prm_cd_titulo       IN NUMBER,
    prm_dt_referencia   IN DATE DEFAULT TRUNC(SYSDATE)
  ) RETURN NUMBER;

  -- Juros simples pro rata dia (pc ao mês / 30 * dias de atraso)
  FUNCTION f_calcula_juros (
    prm_vl_base         IN NUMBER,
    prm_dt_vencimento   IN DATE,
    prm_dt_referencia   IN DATE,
    prm_pc_juros_mes    IN NUMBER
  ) RETURN NUMBER;

  -- Multa por atraso (percentual único, se referência > vencimento)
  FUNCTION f_calcula_multa (
    prm_vl_base         IN NUMBER,
    prm_dt_vencimento   IN DATE,
    prm_dt_referencia   IN DATE,
    prm_pc_multa        IN NUMBER
  ) RETURN NUMBER;

  -- Juros e multa do saldo do título, usando os percentuais da carteira de cobrança
  -- do título (sem carteira = sem encargos)
  FUNCTION f_calcula_encargos_titulo (
    prm_cd_titulo       IN NUMBER,
    prm_dt_referencia   IN DATE DEFAULT TRUNC(SYSDATE)
  ) RETURN typ_rc_encargos;

  -- Parcelas pela condição de pagamento (vencimento = base + nr_dias; a diferença
  -- de arredondamento fica na última parcela)
  FUNCTION f_gera_parcelas (
    prm_cd_condicao_pagamento IN NUMBER,
    prm_vl_total              IN NUMBER,
    prm_dt_base               IN DATE
  ) RETURN typ_vt_parcela;

  -- Parcelas mensais iguais a partir do primeiro vencimento
  FUNCTION f_gera_parcelas_mensais (
    prm_qt_parcelas           IN NUMBER,
    prm_vl_total              IN NUMBER,
    prm_dt_primeiro_vencimento IN DATE
  ) RETURN typ_vt_parcela;

  -- Saldo da conta (saldo inicial + movimentos até a data; null = todos)
  FUNCTION f_saldo_conta (
    prm_cd_conta_bancaria     IN NUMBER,
    prm_dt_referencia         IN DATE DEFAULT NULL
  ) RETURN NUMBER;

  ------------------------------------------------------------------
  -- PROCEDURES - TÍTULOS
  ------------------------------------------------------------------

  -- Inclui (prm_cd_titulo nulo) ou altera título. Só altera título aberto e sem baixas.
  PROCEDURE p_salva_titulo (
    prm_cd_titulo          IN OUT NUMBER,
    prm_cd_empresa         IN NUMBER,
    prm_cd_estabelecimento IN NUMBER,
    prm_dm_tipo            IN VARCHAR2,
    prm_cd_pessoa          IN NUMBER,
    prm_nr_documento       IN VARCHAR2,
    prm_dt_emissao         IN DATE,
    prm_dt_vencimento      IN DATE,
    prm_vl_original        IN NUMBER,
    prm_nr_parcela         IN NUMBER   DEFAULT 1,
    prm_qt_parcelas        IN NUMBER   DEFAULT 1,
    prm_dt_competencia     IN DATE     DEFAULT NULL,
    prm_cd_forma_pagamento IN NUMBER   DEFAULT NULL,
    prm_cd_conta_bancaria  IN NUMBER   DEFAULT NULL,
    prm_cd_plano_conta     IN NUMBER   DEFAULT NULL,
    prm_cd_centro_custo    IN NUMBER   DEFAULT NULL,
    prm_cd_carteira        IN NUMBER   DEFAULT NULL,
    prm_ds_historico       IN VARCHAR2 DEFAULT NULL,
    prm_dm_origem          IN VARCHAR2 DEFAULT cns_dm_origem_manual,
    prm_nr_origem          IN NUMBER   DEFAULT NULL,
    prm_cd_unificacao      IN NUMBER   DEFAULT NULL
  );

  -- Gera os títulos (parcelas) de um documento pela condição de pagamento
  PROCEDURE p_gera_titulos_condicao (
    prm_cd_empresa            IN NUMBER,
    prm_cd_estabelecimento    IN NUMBER,
    prm_dm_tipo               IN VARCHAR2,
    prm_cd_pessoa             IN NUMBER,
    prm_nr_documento          IN VARCHAR2,
    prm_dt_emissao            IN DATE,
    prm_vl_total              IN NUMBER,
    prm_cd_condicao_pagamento IN NUMBER,
    prm_cd_forma_pagamento    IN NUMBER   DEFAULT NULL,
    prm_cd_conta_bancaria     IN NUMBER   DEFAULT NULL,
    prm_cd_plano_conta        IN NUMBER   DEFAULT NULL,
    prm_cd_centro_custo       IN NUMBER   DEFAULT NULL,
    prm_cd_carteira           IN NUMBER   DEFAULT NULL,
    prm_dt_competencia        IN DATE     DEFAULT NULL,
    prm_ds_historico          IN VARCHAR2 DEFAULT NULL,
    prm_dm_origem             IN VARCHAR2 DEFAULT cns_dm_origem_manual,
    prm_nr_origem             IN NUMBER   DEFAULT NULL
  );

  -- Cancela título aberto e sem baixas
  PROCEDURE p_cancela_titulo (
    prm_cd_titulo       IN NUMBER,
    prm_ds_motivo       IN VARCHAR2 DEFAULT NULL
  );

  ------------------------------------------------------------------
  -- PROCEDURES - BAIXAS
  ------------------------------------------------------------------

  -- Baixa total ou parcial. prm_vl_principal abate o saldo; o valor em caixa é
  -- principal + juros + multa - desconto e gera o movimento da conta
  -- (entrada para receber, saída para pagar).
  PROCEDURE p_baixa_titulo (
    prm_cd_titulo          IN  NUMBER,
    prm_cd_conta_bancaria  IN  NUMBER,
    prm_vl_principal       IN  NUMBER,
    prm_cd_baixa           OUT NUMBER,
    prm_dt_baixa           IN  DATE     DEFAULT TRUNC(SYSDATE),
    prm_cd_forma_pagamento IN  NUMBER   DEFAULT NULL,
    prm_vl_juros           IN  NUMBER   DEFAULT 0,
    prm_vl_multa           IN  NUMBER   DEFAULT 0,
    prm_vl_desconto        IN  NUMBER   DEFAULT 0,
    prm_dt_credito         IN  DATE     DEFAULT NULL,
    prm_ds_observacao      IN  VARCHAR2 DEFAULT NULL
  );

  -- Estorna a baixa (lança movimento contrário). Não estorna se já conciliada.
  PROCEDURE p_estorna_baixa (
    prm_cd_baixa        IN NUMBER,
    prm_ds_motivo       IN VARCHAR2 DEFAULT NULL
  );

  ------------------------------------------------------------------
  -- PROCEDURES - TRANSFERÊNCIAS
  ------------------------------------------------------------------

  -- Transferência entre contas da mesma empresa (estabelecimentos podem ser diferentes)
  PROCEDURE p_transfere_entre_contas (
    prm_cd_empresa         IN  NUMBER,
    prm_cd_estabelecimento IN  NUMBER,
    prm_cd_conta_origem    IN  NUMBER,
    prm_cd_conta_destino   IN  NUMBER,
    prm_vl_transferencia   IN  NUMBER,
    prm_cd_transferencia   OUT NUMBER,
    prm_dt_transferencia   IN  DATE     DEFAULT TRUNC(SYSDATE),
    prm_ds_historico       IN  VARCHAR2 DEFAULT NULL
  );

  PROCEDURE p_estorna_transferencia (
    prm_cd_transferencia IN NUMBER
  );

  ------------------------------------------------------------------
  -- PROCEDURES - UNIFICAÇÃO DE TÍTULOS
  ------------------------------------------------------------------

  -- Unifica títulos do mesmo tipo e da mesma pessoa em novos títulos.
  -- Parcelas: pela condição de pagamento (base = data da unificação) ou, sem
  -- condição, prm_qt_parcelas mensais a partir de prm_dt_primeiro_vencimento.
  PROCEDURE p_unifica_titulos (
    prm_cd_empresa             IN  NUMBER,
    prm_cd_estabelecimento     IN  NUMBER,
    prm_vt_cd_titulo           IN  typ_vt_cd_titulo,
    prm_cd_unificacao          OUT NUMBER,
    prm_dt_unificacao          IN  DATE     DEFAULT TRUNC(SYSDATE),
    prm_cd_condicao_pagamento  IN  NUMBER   DEFAULT NULL,
    prm_qt_parcelas            IN  NUMBER   DEFAULT 1,
    prm_dt_primeiro_vencimento IN  DATE     DEFAULT NULL,
    prm_cd_forma_pagamento     IN  NUMBER   DEFAULT NULL,
    prm_dm_calcula_encargos    IN  VARCHAR2 DEFAULT cns_dm_sim,
    prm_vl_desconto            IN  NUMBER   DEFAULT 0,
    prm_ds_observacao          IN  VARCHAR2 DEFAULT NULL
  );

  -- Versão para o APEX: lista de títulos separada por ":" (valor de checkbox/shuttle)
  PROCEDURE p_unifica_titulos (
    prm_cd_empresa             IN  NUMBER,
    prm_cd_estabelecimento     IN  NUMBER,
    prm_ds_cd_titulos          IN  VARCHAR2,
    prm_cd_unificacao          OUT NUMBER,
    prm_dt_unificacao          IN  DATE     DEFAULT TRUNC(SYSDATE),
    prm_cd_condicao_pagamento  IN  NUMBER   DEFAULT NULL,
    prm_qt_parcelas            IN  NUMBER   DEFAULT 1,
    prm_dt_primeiro_vencimento IN  DATE     DEFAULT NULL,
    prm_cd_forma_pagamento     IN  NUMBER   DEFAULT NULL,
    prm_dm_calcula_encargos    IN  VARCHAR2 DEFAULT cns_dm_sim,
    prm_vl_desconto            IN  NUMBER   DEFAULT 0,
    prm_ds_observacao          IN  VARCHAR2 DEFAULT NULL
  );

  -- Estorna a unificação: cancela os títulos gerados (se sem baixa) e devolve
  -- saldo e situação dos títulos originais
  PROCEDURE p_estorna_unificacao (
    prm_cd_unificacao   IN NUMBER,
    prm_ds_motivo       IN VARCHAR2 DEFAULT NULL
  );

  ------------------------------------------------------------------
  -- PROCEDURES - CONCILIAÇÃO
  ------------------------------------------------------------------

  -- Concilia item do extrato com movimento (mesma conta, mesmo sentido e valor)
  PROCEDURE p_concilia_movimento (
    prm_cd_extrato_item IN NUMBER,
    prm_cd_movimento    IN NUMBER
  );

  PROCEDURE p_desconcilia_movimento (
    prm_cd_extrato_item IN NUMBER
  );
  
  procedure p_salvar_form_pag_condicao(prm_cd_condicao fin_condicao_pagamento_forma.cd_condicao_pagamento%type,
                                       prm_cd_forma    fin_condicao_pagamento_forma.cd_forma_pagamento%type,
                                       prm_nr_ordem    fin_condicao_pagamento_forma.nr_ordem%type);

END k_financeiro;
/
CREATE OR REPLACE PACKAGE BODY k_financeiro AS

  ------------------------------------------------------------------
  -- PRIVADAS
  ------------------------------------------------------------------

  -- Busca a conta e valida (existência e, opcionalmente, situação ativa)
  FUNCTION f_busca_conta (
    prm_cd_conta_bancaria IN NUMBER,
    prm_dm_exige_ativa    IN VARCHAR2 DEFAULT cns_dm_sim
  ) RETURN fin_conta_bancaria%ROWTYPE IS
    CURSOR cur_conta (prm_cd_chave NUMBER) IS
      SELECT *
        FROM fin_conta_bancaria
       WHERE cd_conta_bancaria = prm_cd_chave;
    aux_rc_conta fin_conta_bancaria%ROWTYPE;
  BEGIN
    OPEN cur_conta (prm_cd_conta_bancaria);
    FETCH cur_conta INTO aux_rc_conta;
    CLOSE cur_conta;

    IF aux_rc_conta.cd_conta_bancaria IS NULL THEN
      raise_application_error(cns_nr_erro_conta,
        'Conta bancária ' || prm_cd_conta_bancaria || ' não encontrada.');
    END IF;

    IF prm_dm_exige_ativa = cns_dm_sim AND aux_rc_conta.dm_situacao <> 'A' THEN
      raise_application_error(cns_nr_erro_conta,
        'Conta bancária ' || prm_cd_conta_bancaria || ' está inativa.');
    END IF;

    RETURN aux_rc_conta;
  END f_busca_conta;

  -- Grava o movimento da conta (empresa e estabelecimento vêm da conta)
  PROCEDURE p_grava_movimento (
    prm_cd_conta_bancaria IN NUMBER,
    prm_dt_movimento      IN DATE,
    prm_dm_tipo           IN VARCHAR2,
    prm_vl_movimento      IN NUMBER,
    prm_dm_origem         IN VARCHAR2,
    prm_cd_baixa          IN NUMBER   DEFAULT NULL,
    prm_cd_transferencia  IN NUMBER   DEFAULT NULL,
    prm_ds_historico      IN VARCHAR2 DEFAULT NULL,
    prm_dm_exige_ativa    IN VARCHAR2 DEFAULT cns_dm_sim
  ) IS
    aux_rc_conta fin_conta_bancaria%ROWTYPE;
  BEGIN
    aux_rc_conta := f_busca_conta(prm_cd_conta_bancaria, prm_dm_exige_ativa);

    INSERT INTO fin_movimento (
      cd_empresa, cd_estabelecimento, cd_conta_bancaria, dt_movimento, dm_tipo,
      vl_movimento, dm_origem, cd_baixa, cd_transferencia, ds_historico, dm_conciliado
    ) VALUES (
      aux_rc_conta.cd_empresa, aux_rc_conta.cd_estabelecimento, prm_cd_conta_bancaria,
      prm_dt_movimento, prm_dm_tipo, prm_vl_movimento, prm_dm_origem,
      prm_cd_baixa, prm_cd_transferencia, SUBSTR(prm_ds_historico, 1, 200), cns_dm_nao
    );
  END p_grava_movimento;

  -- Converte lista "1:2:3" em coleção de números
  FUNCTION f_converte_lista (
    prm_ds_lista IN VARCHAR2
  ) RETURN typ_vt_cd_titulo IS
    aux_vt_cd_titulo typ_vt_cd_titulo;
    aux_ds_resto     VARCHAR2(32767);
    aux_nr_pos       PLS_INTEGER;
    aux_ds_item      VARCHAR2(100);
  BEGIN
    IF prm_ds_lista IS NULL THEN
      RETURN aux_vt_cd_titulo;
    END IF;

    aux_ds_resto := prm_ds_lista || ':';
    LOOP
      aux_nr_pos := INSTR(aux_ds_resto, ':');
      EXIT WHEN aux_nr_pos = 0;
      aux_ds_item := TRIM(SUBSTR(aux_ds_resto, 1, aux_nr_pos - 1));
      IF aux_ds_item IS NOT NULL THEN
        aux_vt_cd_titulo(aux_vt_cd_titulo.COUNT + 1) := TO_NUMBER(aux_ds_item);
      END IF;
      aux_ds_resto := SUBSTR(aux_ds_resto, aux_nr_pos + 1);
    END LOOP;

    RETURN aux_vt_cd_titulo;
  EXCEPTION
    WHEN VALUE_ERROR OR INVALID_NUMBER THEN
      raise_application_error(cns_nr_erro_param,
        'Lista de títulos inválida: ' || SUBSTR(prm_ds_lista, 1, 200));
  END f_converte_lista;

  ------------------------------------------------------------------
  -- FUNCTIONS
  ------------------------------------------------------------------

  FUNCTION f_busca_saldo_titulo (
    prm_cd_titulo IN NUMBER
  ) RETURN NUMBER IS
    aux_vl_saldo NUMBER;
  BEGIN
    SELECT vl_saldo
      INTO aux_vl_saldo
      FROM fin_titulo
     WHERE cd_titulo = prm_cd_titulo;

    RETURN aux_vl_saldo;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      raise_application_error(cns_nr_erro_titulo,
        'Título ' || prm_cd_titulo || ' não encontrado.');
  END f_busca_saldo_titulo;

  FUNCTION f_dias_atraso (
    prm_cd_titulo     IN NUMBER,
    prm_dt_referencia IN DATE DEFAULT TRUNC(SYSDATE)
  ) RETURN NUMBER IS
    aux_dt_vencimento DATE;
    aux_vl_saldo      NUMBER;
    aux_dm_situacao   VARCHAR2(1);
  BEGIN
    SELECT dt_vencimento, vl_saldo, dm_situacao
      INTO aux_dt_vencimento, aux_vl_saldo, aux_dm_situacao
      FROM fin_titulo
     WHERE cd_titulo = prm_cd_titulo;

    IF aux_vl_saldo <= 0 OR aux_dm_situacao NOT IN (cns_dm_sit_aberto, cns_dm_sit_parcial) THEN
      RETURN 0;
    END IF;

    RETURN GREATEST(TRUNC(prm_dt_referencia) - TRUNC(aux_dt_vencimento), 0);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      raise_application_error(cns_nr_erro_titulo,
        'Título ' || prm_cd_titulo || ' não encontrado.');
  END f_dias_atraso;

  FUNCTION f_calcula_juros (
    prm_vl_base       IN NUMBER,
    prm_dt_vencimento IN DATE,
    prm_dt_referencia IN DATE,
    prm_pc_juros_mes  IN NUMBER
  ) RETURN NUMBER IS
    aux_nr_dias NUMBER;
  BEGIN
    aux_nr_dias := GREATEST(TRUNC(prm_dt_referencia) - TRUNC(prm_dt_vencimento), 0);

    RETURN ROUND(NVL(prm_vl_base, 0) * NVL(prm_pc_juros_mes, 0) / 100
                 / cns_nr_dias_mes * aux_nr_dias, 2);
  END f_calcula_juros;

  FUNCTION f_calcula_multa (
    prm_vl_base       IN NUMBER,
    prm_dt_vencimento IN DATE,
    prm_dt_referencia IN DATE,
    prm_pc_multa      IN NUMBER
  ) RETURN NUMBER IS
  BEGIN
    IF TRUNC(prm_dt_referencia) <= TRUNC(prm_dt_vencimento) THEN
      RETURN 0;
    END IF;

    RETURN ROUND(NVL(prm_vl_base, 0) * NVL(prm_pc_multa, 0) / 100, 2);
  END f_calcula_multa;

  FUNCTION f_calcula_encargos_titulo (
    prm_cd_titulo     IN NUMBER,
    prm_dt_referencia IN DATE DEFAULT TRUNC(SYSDATE)
  ) RETURN typ_rc_encargos IS
    CURSOR cur_titulo (prm_cd_chave NUMBER) IS
      SELECT t.vl_saldo,
             t.dt_vencimento,
             NVL(c.pc_multa, 0)     AS pc_multa,
             NVL(c.pc_juros_mes, 0) AS pc_juros_mes
        FROM fin_titulo t
        LEFT JOIN fin_carteira_cobranca c ON c.cd_carteira = t.cd_carteira
       WHERE t.cd_titulo = prm_cd_chave;
    aux_rc_titulo    cur_titulo%ROWTYPE;
    aux_rc_encargos  typ_rc_encargos;
  BEGIN
    OPEN cur_titulo (prm_cd_titulo);
    FETCH cur_titulo INTO aux_rc_titulo;
    IF cur_titulo%NOTFOUND THEN
      CLOSE cur_titulo;
      raise_application_error(cns_nr_erro_titulo,
        'Título ' || prm_cd_titulo || ' não encontrado.');
    END IF;
    CLOSE cur_titulo;

    aux_rc_encargos.vl_juros := f_calcula_juros(aux_rc_titulo.vl_saldo, aux_rc_titulo.dt_vencimento,
                                                prm_dt_referencia, aux_rc_titulo.pc_juros_mes);
    aux_rc_encargos.vl_multa := f_calcula_multa(aux_rc_titulo.vl_saldo, aux_rc_titulo.dt_vencimento,
                                                prm_dt_referencia, aux_rc_titulo.pc_multa);
    RETURN aux_rc_encargos;
  END f_calcula_encargos_titulo;

  FUNCTION f_gera_parcelas (
    prm_cd_condicao_pagamento IN NUMBER,
    prm_vl_total              IN NUMBER,
    prm_dt_base               IN DATE
  ) RETURN typ_vt_parcela IS
    CURSOR cur_parcela (prm_cd_chave NUMBER) IS
      SELECT nr_parcela, nr_dias, pc_valor
        FROM fin_condicao_pagamento_parcela
       WHERE cd_condicao_pagamento = prm_cd_chave
       ORDER BY nr_parcela;
    aux_vt_parcela typ_vt_parcela;
    aux_nr_idx     PLS_INTEGER := 0;
    aux_vl_soma    NUMBER := 0;
    aux_pc_soma    NUMBER := 0;
  BEGIN
    IF NVL(prm_vl_total, 0) <= 0 OR prm_dt_base IS NULL OR prm_cd_condicao_pagamento IS NULL THEN
      raise_application_error(cns_nr_erro_param,
        'Informe condição de pagamento, valor total (> 0) e data base.');
    END IF;

    FOR aux_rc_parcela IN cur_parcela (prm_cd_condicao_pagamento) LOOP
      aux_nr_idx := aux_nr_idx + 1;
      aux_vt_parcela(aux_nr_idx).nr_parcela    := aux_nr_idx;
      aux_vt_parcela(aux_nr_idx).dt_vencimento := TRUNC(prm_dt_base) + aux_rc_parcela.nr_dias;
      aux_vt_parcela(aux_nr_idx).vl_parcela    := ROUND(prm_vl_total * aux_rc_parcela.pc_valor / 100, 2);
      aux_vl_soma := aux_vl_soma + aux_vt_parcela(aux_nr_idx).vl_parcela;
      aux_pc_soma := aux_pc_soma + aux_rc_parcela.pc_valor;
    END LOOP;

    IF aux_nr_idx = 0 THEN
      raise_application_error(cns_nr_erro_param,
        'Condição de pagamento ' || prm_cd_condicao_pagamento || ' sem parcelas cadastradas.');
    END IF;

    IF ABS(aux_pc_soma - 100) > 0.0001 THEN
      raise_application_error(cns_nr_erro_param,
        'Percentuais da condição de pagamento ' || prm_cd_condicao_pagamento || ' não somam 100%.');
    END IF;

    -- diferença de arredondamento na última parcela
    aux_vt_parcela(aux_nr_idx).vl_parcela :=
      aux_vt_parcela(aux_nr_idx).vl_parcela + (prm_vl_total - aux_vl_soma);

    RETURN aux_vt_parcela;
  END f_gera_parcelas;

  FUNCTION f_gera_parcelas_mensais (
    prm_qt_parcelas            IN NUMBER,
    prm_vl_total               IN NUMBER,
    prm_dt_primeiro_vencimento IN DATE
  ) RETURN typ_vt_parcela IS
    aux_vt_parcela typ_vt_parcela;
    aux_vl_parcela NUMBER;
  BEGIN
    IF NVL(prm_qt_parcelas, 0) < 1 OR NVL(prm_vl_total, 0) <= 0 OR prm_dt_primeiro_vencimento IS NULL THEN
      raise_application_error(cns_nr_erro_param,
        'Informe quantidade de parcelas (>= 1), valor total (> 0) e primeiro vencimento.');
    END IF;

    aux_vl_parcela := ROUND(prm_vl_total / prm_qt_parcelas, 2);

    FOR aux_nr_idx IN 1 .. prm_qt_parcelas LOOP
      aux_vt_parcela(aux_nr_idx).nr_parcela    := aux_nr_idx;
      aux_vt_parcela(aux_nr_idx).dt_vencimento := ADD_MONTHS(TRUNC(prm_dt_primeiro_vencimento), aux_nr_idx - 1);
      aux_vt_parcela(aux_nr_idx).vl_parcela    := aux_vl_parcela;
    END LOOP;

    -- última parcela absorve a diferença de arredondamento
    aux_vt_parcela(prm_qt_parcelas).vl_parcela :=
      prm_vl_total - aux_vl_parcela * (prm_qt_parcelas - 1);

    RETURN aux_vt_parcela;
  END f_gera_parcelas_mensais;

  FUNCTION f_saldo_conta (
    prm_cd_conta_bancaria IN NUMBER,
    prm_dt_referencia     IN DATE DEFAULT NULL
  ) RETURN NUMBER IS
    aux_rc_conta fin_conta_bancaria%ROWTYPE;
    aux_vl_mov   NUMBER;
  BEGIN
    aux_rc_conta := f_busca_conta(prm_cd_conta_bancaria, cns_dm_nao);

    SELECT NVL(SUM(CASE dm_tipo
                     WHEN cns_dm_mov_entrada THEN vl_movimento
                     ELSE -vl_movimento
                   END), 0)
      INTO aux_vl_mov
      FROM fin_movimento
     WHERE cd_conta_bancaria = prm_cd_conta_bancaria
       AND dt_movimento >= aux_rc_conta.dt_saldo_inicial
       AND (prm_dt_referencia IS NULL OR dt_movimento <= TRUNC(prm_dt_referencia));

    RETURN aux_rc_conta.vl_saldo_inicial + aux_vl_mov;
  END f_saldo_conta;

  ------------------------------------------------------------------
  -- TÍTULOS
  ------------------------------------------------------------------

  PROCEDURE p_salva_titulo (
    prm_cd_titulo          IN OUT NUMBER,
    prm_cd_empresa         IN NUMBER,
    prm_cd_estabelecimento IN NUMBER,
    prm_dm_tipo            IN VARCHAR2,
    prm_cd_pessoa          IN NUMBER,
    prm_nr_documento       IN VARCHAR2,
    prm_dt_emissao         IN DATE,
    prm_dt_vencimento      IN DATE,
    prm_vl_original        IN NUMBER,
    prm_nr_parcela         IN NUMBER   DEFAULT 1,
    prm_qt_parcelas        IN NUMBER   DEFAULT 1,
    prm_dt_competencia     IN DATE     DEFAULT NULL,
    prm_cd_forma_pagamento IN NUMBER   DEFAULT NULL,
    prm_cd_conta_bancaria  IN NUMBER   DEFAULT NULL,
    prm_cd_plano_conta     IN NUMBER   DEFAULT NULL,
    prm_cd_centro_custo    IN NUMBER   DEFAULT NULL,
    prm_cd_carteira        IN NUMBER   DEFAULT NULL,
    prm_ds_historico       IN VARCHAR2 DEFAULT NULL,
    prm_dm_origem          IN VARCHAR2 DEFAULT cns_dm_origem_manual,
    prm_nr_origem          IN NUMBER   DEFAULT NULL,
    prm_cd_unificacao      IN NUMBER   DEFAULT NULL
  ) IS
    CURSOR cur_titulo (prm_cd_chave NUMBER) IS
      SELECT cd_empresa, cd_estabelecimento, dm_tipo, cd_pessoa, dm_situacao, vl_pago
        FROM fin_titulo
       WHERE cd_titulo = prm_cd_chave
         FOR UPDATE;
    aux_rc_titulo cur_titulo%ROWTYPE;
  BEGIN
    -- validações
    IF NVL(prm_dm_tipo, '#') NOT IN (cns_dm_tipo_pagar, cns_dm_tipo_receber) THEN
      raise_application_error(cns_nr_erro_param, 'Tipo do título inválido (use P ou R).');
    END IF;

    IF prm_cd_empresa IS NULL OR prm_cd_estabelecimento IS NULL OR prm_cd_pessoa IS NULL
       OR prm_nr_documento IS NULL OR prm_dt_emissao IS NULL OR prm_dt_vencimento IS NULL THEN
      raise_application_error(cns_nr_erro_param,
        'Empresa, estabelecimento, pessoa, documento, emissão e vencimento são obrigatórios.');
    END IF;

    IF NVL(prm_vl_original, 0) <= 0 THEN
      raise_application_error(cns_nr_erro_param, 'O valor do título deve ser maior que zero.');
    END IF;

    IF prm_dt_vencimento < TRUNC(prm_dt_emissao) THEN
      raise_application_error(cns_nr_erro_param, 'O vencimento não pode ser anterior à emissão.');
    END IF;

    IF NVL(prm_qt_parcelas, 0) < 1 OR NVL(prm_nr_parcela, 0) < 1 OR prm_nr_parcela > prm_qt_parcelas THEN
      raise_application_error(cns_nr_erro_param, 'Número/quantidade de parcelas inválido.');
    END IF;

    IF prm_cd_titulo IS NULL THEN
      INSERT INTO fin_titulo (
        cd_empresa, cd_estabelecimento, dm_tipo, cd_pessoa, nr_documento, nr_parcela, qt_parcelas,
        dt_emissao, dt_competencia, dt_vencimento, vl_original, vl_saldo, dm_situacao,
        cd_forma_pagamento, cd_conta_bancaria, cd_plano_conta, cd_centro_custo, cd_carteira,
        ds_historico, dm_origem, nr_origem, cd_unificacao
      ) VALUES (
        prm_cd_empresa, prm_cd_estabelecimento, prm_dm_tipo, prm_cd_pessoa, prm_nr_documento,
        prm_nr_parcela, prm_qt_parcelas, TRUNC(prm_dt_emissao), TRUNC(prm_dt_competencia),
        TRUNC(prm_dt_vencimento), prm_vl_original, prm_vl_original, cns_dm_sit_aberto,
        prm_cd_forma_pagamento, prm_cd_conta_bancaria, prm_cd_plano_conta, prm_cd_centro_custo,
        prm_cd_carteira, prm_ds_historico, NVL(prm_dm_origem, cns_dm_origem_manual), prm_nr_origem,
        prm_cd_unificacao
      )
      RETURNING cd_titulo INTO prm_cd_titulo;
    ELSE
      OPEN cur_titulo (prm_cd_titulo);
      FETCH cur_titulo INTO aux_rc_titulo;
      IF cur_titulo%NOTFOUND THEN
        CLOSE cur_titulo;
        raise_application_error(cns_nr_erro_titulo, 'Título ' || prm_cd_titulo || ' não encontrado.');
      END IF;

      IF aux_rc_titulo.dm_situacao <> cns_dm_sit_aberto OR aux_rc_titulo.vl_pago <> 0 THEN
        CLOSE cur_titulo;
        raise_application_error(cns_nr_erro_titulo,
          'Só é possível alterar título aberto e sem baixas.');
      END IF;

      IF aux_rc_titulo.cd_empresa <> prm_cd_empresa
         OR aux_rc_titulo.cd_estabelecimento <> prm_cd_estabelecimento
         OR aux_rc_titulo.dm_tipo <> prm_dm_tipo
         OR aux_rc_titulo.cd_pessoa <> prm_cd_pessoa THEN
        CLOSE cur_titulo;
        raise_application_error(cns_nr_erro_titulo,
          'Empresa, estabelecimento, tipo e pessoa não podem ser alterados.');
      END IF;

      UPDATE fin_titulo
         SET nr_documento       = prm_nr_documento,
             nr_parcela         = prm_nr_parcela,
             qt_parcelas        = prm_qt_parcelas,
             dt_emissao         = TRUNC(prm_dt_emissao),
             dt_competencia     = TRUNC(prm_dt_competencia),
             dt_vencimento      = TRUNC(prm_dt_vencimento),
             vl_original        = prm_vl_original,
             vl_saldo           = prm_vl_original,
             cd_forma_pagamento = prm_cd_forma_pagamento,
             cd_conta_bancaria  = prm_cd_conta_bancaria,
             cd_plano_conta     = prm_cd_plano_conta,
             cd_centro_custo    = prm_cd_centro_custo,
             cd_carteira        = prm_cd_carteira,
             ds_historico       = prm_ds_historico
       WHERE CURRENT OF cur_titulo;
      CLOSE cur_titulo;
    END IF;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      raise_application_error(cns_nr_erro_titulo,
        'Já existe título com o documento ' || prm_nr_documento || ' parcela ' || prm_nr_parcela ||
        ' para esta pessoa neste estabelecimento.');
  END p_salva_titulo;

  PROCEDURE p_gera_titulos_condicao (
    prm_cd_empresa            IN NUMBER,
    prm_cd_estabelecimento    IN NUMBER,
    prm_dm_tipo               IN VARCHAR2,
    prm_cd_pessoa             IN NUMBER,
    prm_nr_documento          IN VARCHAR2,
    prm_dt_emissao            IN DATE,
    prm_vl_total              IN NUMBER,
    prm_cd_condicao_pagamento IN NUMBER,
    prm_cd_forma_pagamento    IN NUMBER   DEFAULT NULL,
    prm_cd_conta_bancaria     IN NUMBER   DEFAULT NULL,
    prm_cd_plano_conta        IN NUMBER   DEFAULT NULL,
    prm_cd_centro_custo       IN NUMBER   DEFAULT NULL,
    prm_cd_carteira           IN NUMBER   DEFAULT NULL,
    prm_dt_competencia        IN DATE     DEFAULT NULL,
    prm_ds_historico          IN VARCHAR2 DEFAULT NULL,
    prm_dm_origem             IN VARCHAR2 DEFAULT cns_dm_origem_manual,
    prm_nr_origem             IN NUMBER   DEFAULT NULL
  ) IS
    aux_vt_parcela typ_vt_parcela;
    aux_cd_titulo  NUMBER;
  BEGIN
    aux_vt_parcela := f_gera_parcelas(prm_cd_condicao_pagamento, prm_vl_total, prm_dt_emissao);

    FOR aux_nr_idx IN aux_vt_parcela.FIRST .. aux_vt_parcela.LAST LOOP
      aux_cd_titulo := NULL;
      p_salva_titulo(
        prm_cd_titulo          => aux_cd_titulo,
        prm_cd_empresa         => prm_cd_empresa,
        prm_cd_estabelecimento => prm_cd_estabelecimento,
        prm_dm_tipo            => prm_dm_tipo,
        prm_cd_pessoa          => prm_cd_pessoa,
        prm_nr_documento       => prm_nr_documento,
        prm_dt_emissao         => prm_dt_emissao,
        prm_dt_vencimento      => aux_vt_parcela(aux_nr_idx).dt_vencimento,
        prm_vl_original        => aux_vt_parcela(aux_nr_idx).vl_parcela,
        prm_nr_parcela         => aux_vt_parcela(aux_nr_idx).nr_parcela,
        prm_qt_parcelas        => aux_vt_parcela.COUNT,
        prm_dt_competencia     => prm_dt_competencia,
        prm_cd_forma_pagamento => prm_cd_forma_pagamento,
        prm_cd_conta_bancaria  => prm_cd_conta_bancaria,
        prm_cd_plano_conta     => prm_cd_plano_conta,
        prm_cd_centro_custo    => prm_cd_centro_custo,
        prm_cd_carteira        => prm_cd_carteira,
        prm_ds_historico       => prm_ds_historico,
        prm_dm_origem          => prm_dm_origem,
        prm_nr_origem          => prm_nr_origem
      );
    END LOOP;
  END p_gera_titulos_condicao;

  PROCEDURE p_cancela_titulo (
    prm_cd_titulo IN NUMBER,
    prm_ds_motivo IN VARCHAR2 DEFAULT NULL
  ) IS
    CURSOR cur_titulo (prm_cd_chave NUMBER) IS
      SELECT dm_situacao, vl_pago, ds_historico
        FROM fin_titulo
       WHERE cd_titulo = prm_cd_chave
         FOR UPDATE;
    aux_rc_titulo cur_titulo%ROWTYPE;
  BEGIN
    OPEN cur_titulo (prm_cd_titulo);
    FETCH cur_titulo INTO aux_rc_titulo;
    IF cur_titulo%NOTFOUND THEN
      CLOSE cur_titulo;
      raise_application_error(cns_nr_erro_titulo, 'Título ' || prm_cd_titulo || ' não encontrado.');
    END IF;

    IF aux_rc_titulo.dm_situacao <> cns_dm_sit_aberto OR aux_rc_titulo.vl_pago <> 0 THEN
      CLOSE cur_titulo;
      raise_application_error(cns_nr_erro_titulo,
        'Só é possível cancelar título aberto e sem baixas.');
    END IF;

    UPDATE fin_titulo
       SET dm_situacao  = cns_dm_sit_cancelado,
           vl_saldo     = 0,
           ds_historico = SUBSTR(aux_rc_titulo.ds_historico ||
                                 CASE WHEN prm_ds_motivo IS NOT NULL
                                      THEN ' | Cancelado: ' || prm_ds_motivo END, 1, 500)
     WHERE CURRENT OF cur_titulo;
    CLOSE cur_titulo;
  END p_cancela_titulo;

  ------------------------------------------------------------------
  -- BAIXAS
  ------------------------------------------------------------------

  PROCEDURE p_baixa_titulo (
    prm_cd_titulo          IN  NUMBER,
    prm_cd_conta_bancaria  IN  NUMBER,
    prm_vl_principal       IN  NUMBER,
    prm_cd_baixa           OUT NUMBER,
    prm_dt_baixa           IN  DATE     DEFAULT TRUNC(SYSDATE),
    prm_cd_forma_pagamento IN  NUMBER   DEFAULT NULL,
    prm_vl_juros           IN  NUMBER   DEFAULT 0,
    prm_vl_multa           IN  NUMBER   DEFAULT 0,
    prm_vl_desconto        IN  NUMBER   DEFAULT 0,
    prm_dt_credito         IN  DATE     DEFAULT NULL,
    prm_ds_observacao      IN  VARCHAR2 DEFAULT NULL
  ) IS
    CURSOR cur_titulo (prm_cd_chave NUMBER) IS
      SELECT cd_empresa, cd_estabelecimento, dm_tipo, dm_situacao, vl_saldo, cd_forma_pagamento,
             nr_documento, nr_parcela
        FROM fin_titulo
       WHERE cd_titulo = prm_cd_chave
         FOR UPDATE;
    aux_rc_titulo        cur_titulo%ROWTYPE;
    aux_rc_conta         fin_conta_bancaria%ROWTYPE;
    aux_vl_juros         NUMBER := NVL(prm_vl_juros, 0);
    aux_vl_multa         NUMBER := NVL(prm_vl_multa, 0);
    aux_vl_desconto      NUMBER := NVL(prm_vl_desconto, 0);
    aux_vl_total         NUMBER;
    aux_cd_forma         NUMBER;
    aux_dm_tipo_mov      VARCHAR2(1);
    aux_dt_baixa         DATE := TRUNC(NVL(prm_dt_baixa, SYSDATE));
  BEGIN
    IF NVL(prm_vl_principal, 0) <= 0 THEN
      raise_application_error(cns_nr_erro_baixa, 'O valor principal da baixa deve ser maior que zero.');
    END IF;

    IF aux_vl_juros < 0 OR aux_vl_multa < 0 OR aux_vl_desconto < 0 THEN
      raise_application_error(cns_nr_erro_baixa, 'Juros, multa e desconto não podem ser negativos.');
    END IF;

    OPEN cur_titulo (prm_cd_titulo);
    FETCH cur_titulo INTO aux_rc_titulo;
    IF cur_titulo%NOTFOUND THEN
      CLOSE cur_titulo;
      raise_application_error(cns_nr_erro_titulo, 'Título ' || prm_cd_titulo || ' não encontrado.');
    END IF;
    CLOSE cur_titulo;

    IF aux_rc_titulo.dm_situacao NOT IN (cns_dm_sit_aberto, cns_dm_sit_parcial) THEN
      raise_application_error(cns_nr_erro_baixa,
        'Título ' || prm_cd_titulo || ' não está disponível para baixa (situação ' ||
        aux_rc_titulo.dm_situacao || ').');
    END IF;

    IF prm_vl_principal > aux_rc_titulo.vl_saldo THEN
      raise_application_error(cns_nr_erro_baixa,
        'O valor principal (' || prm_vl_principal || ') excede o saldo do título (' ||
        aux_rc_titulo.vl_saldo || ').');
    END IF;

    aux_rc_conta := f_busca_conta(prm_cd_conta_bancaria);
    IF aux_rc_conta.cd_empresa <> aux_rc_titulo.cd_empresa THEN
      raise_application_error(cns_nr_erro_baixa,
        'A conta bancária pertence a outra empresa.');
    END IF;

    aux_vl_total := prm_vl_principal + aux_vl_juros + aux_vl_multa - aux_vl_desconto;
    IF aux_vl_total < 0 THEN
      raise_application_error(cns_nr_erro_baixa, 'O desconto excede o valor da baixa.');
    END IF;

    aux_cd_forma := NVL(prm_cd_forma_pagamento, aux_rc_titulo.cd_forma_pagamento);

    INSERT INTO fin_baixa (
      cd_empresa, cd_estabelecimento, cd_titulo, cd_conta_bancaria, cd_forma_pagamento,
      dt_baixa, dt_credito, vl_principal, vl_juros, vl_multa, vl_desconto,
      dm_situacao, ds_observacao
    ) VALUES (
      aux_rc_titulo.cd_empresa, aux_rc_titulo.cd_estabelecimento, prm_cd_titulo, prm_cd_conta_bancaria,
      aux_cd_forma, aux_dt_baixa, TRUNC(prm_dt_credito), prm_vl_principal, aux_vl_juros, aux_vl_multa,
      aux_vl_desconto, cns_dm_efetivada, prm_ds_observacao
    )
    RETURNING cd_baixa INTO prm_cd_baixa;

    -- movimento de caixa/banco (se o desconto cobriu tudo não há dinheiro envolvido)
    IF aux_vl_total > 0 THEN
      aux_dm_tipo_mov := CASE aux_rc_titulo.dm_tipo
                           WHEN cns_dm_tipo_receber THEN cns_dm_mov_entrada
                           ELSE cns_dm_mov_saida
                         END;
      p_grava_movimento(
        prm_cd_conta_bancaria => prm_cd_conta_bancaria,
        prm_dt_movimento      => TRUNC(NVL(prm_dt_credito, aux_dt_baixa)),
        prm_dm_tipo           => aux_dm_tipo_mov,
        prm_vl_movimento      => aux_vl_total,
        prm_dm_origem         => cns_dm_origem_baixa,
        prm_cd_baixa          => prm_cd_baixa,
        prm_ds_historico      => 'Baixa do título ' || aux_rc_titulo.nr_documento || '/' || aux_rc_titulo.nr_parcela
      );
    END IF;

    UPDATE fin_titulo
       SET vl_pago      = vl_pago + prm_vl_principal,
           vl_saldo     = vl_saldo - prm_vl_principal,
           vl_juros     = vl_juros + aux_vl_juros,
           vl_multa     = vl_multa + aux_vl_multa,
           vl_desconto  = vl_desconto + aux_vl_desconto,
           dm_situacao  = CASE WHEN vl_saldo - prm_vl_principal = 0
                               THEN cns_dm_sit_quitado
                               ELSE cns_dm_sit_parcial END
     WHERE cd_titulo = prm_cd_titulo;
  END p_baixa_titulo;

  PROCEDURE p_estorna_baixa (
    prm_cd_baixa  IN NUMBER,
    prm_ds_motivo IN VARCHAR2 DEFAULT NULL
  ) IS
    CURSOR cur_baixa (prm_cd_chave NUMBER) IS
      SELECT cd_titulo, vl_principal, vl_juros, vl_multa, vl_desconto, dm_situacao
        FROM fin_baixa
       WHERE cd_baixa = prm_cd_chave
         FOR UPDATE;
    CURSOR cur_titulo (prm_cd_chave NUMBER) IS
      SELECT dm_situacao
        FROM fin_titulo
       WHERE cd_titulo = prm_cd_chave
         FOR UPDATE;
    CURSOR cur_movimento (prm_cd_chave NUMBER) IS
      SELECT cd_conta_bancaria, dm_tipo, vl_movimento
        FROM fin_movimento
       WHERE cd_baixa = prm_cd_chave
         AND dm_origem = cns_dm_origem_baixa;
    aux_rc_baixa      cur_baixa%ROWTYPE;
    aux_rc_titulo     cur_titulo%ROWTYPE;
    aux_nr_conciliado NUMBER;
  BEGIN
    OPEN cur_baixa (prm_cd_baixa);
    FETCH cur_baixa INTO aux_rc_baixa;
    IF cur_baixa%NOTFOUND THEN
      CLOSE cur_baixa;
      raise_application_error(cns_nr_erro_baixa, 'Baixa ' || prm_cd_baixa || ' não encontrada.');
    END IF;
    CLOSE cur_baixa;

    IF aux_rc_baixa.dm_situacao = cns_dm_estornada THEN
      raise_application_error(cns_nr_erro_baixa, 'Baixa ' || prm_cd_baixa || ' já foi estornada.');
    END IF;

    OPEN cur_titulo (aux_rc_baixa.cd_titulo);
    FETCH cur_titulo INTO aux_rc_titulo;
    CLOSE cur_titulo;

    IF aux_rc_titulo.dm_situacao NOT IN (cns_dm_sit_parcial, cns_dm_sit_quitado) THEN
      raise_application_error(cns_nr_erro_baixa,
        'O título da baixa está cancelado ou unificado; não é possível estornar.');
    END IF;

    SELECT COUNT(*)
      INTO aux_nr_conciliado
      FROM fin_movimento
     WHERE cd_baixa = prm_cd_baixa
       AND dm_conciliado = cns_dm_sim;
    IF aux_nr_conciliado > 0 THEN
      raise_application_error(cns_nr_erro_baixa,
        'Baixa já conciliada com o extrato; desfaça a conciliação antes de estornar.');
    END IF;

    -- lançamento contrário para cada movimento da baixa
    FOR aux_rc_movimento IN cur_movimento (prm_cd_baixa) LOOP
      p_grava_movimento(
        prm_cd_conta_bancaria => aux_rc_movimento.cd_conta_bancaria,
        prm_dt_movimento      => TRUNC(SYSDATE),
        prm_dm_tipo           => CASE aux_rc_movimento.dm_tipo
                                   WHEN cns_dm_mov_entrada THEN cns_dm_mov_saida
                                   ELSE cns_dm_mov_entrada END,
        prm_vl_movimento      => aux_rc_movimento.vl_movimento,
        prm_dm_origem         => cns_dm_origem_baixa,
        prm_cd_baixa          => prm_cd_baixa,
        prm_ds_historico      => 'Estorno da baixa ' || prm_cd_baixa,
        prm_dm_exige_ativa    => cns_dm_nao
      );
    END LOOP;

    UPDATE fin_baixa
       SET dm_situacao       = cns_dm_estornada,
           dt_estorno        = TRUNC(SYSDATE),
           ds_motivo_estorno = SUBSTR(prm_ds_motivo, 1, 200)
     WHERE cd_baixa = prm_cd_baixa;

    UPDATE fin_titulo
       SET vl_pago     = vl_pago - aux_rc_baixa.vl_principal,
           vl_saldo    = vl_saldo + aux_rc_baixa.vl_principal,
           vl_juros    = vl_juros - aux_rc_baixa.vl_juros,
           vl_multa    = vl_multa - aux_rc_baixa.vl_multa,
           vl_desconto = vl_desconto - aux_rc_baixa.vl_desconto,
           dm_situacao = CASE WHEN vl_pago - aux_rc_baixa.vl_principal = 0
                              THEN cns_dm_sit_aberto
                              ELSE cns_dm_sit_parcial END
     WHERE cd_titulo = aux_rc_baixa.cd_titulo;
  END p_estorna_baixa;

  ------------------------------------------------------------------
  -- TRANSFERÊNCIAS
  ------------------------------------------------------------------

  PROCEDURE p_transfere_entre_contas (
    prm_cd_empresa         IN  NUMBER,
    prm_cd_estabelecimento IN  NUMBER,
    prm_cd_conta_origem    IN  NUMBER,
    prm_cd_conta_destino   IN  NUMBER,
    prm_vl_transferencia   IN  NUMBER,
    prm_cd_transferencia   OUT NUMBER,
    prm_dt_transferencia   IN  DATE     DEFAULT TRUNC(SYSDATE),
    prm_ds_historico       IN  VARCHAR2 DEFAULT NULL
  ) IS
    aux_rc_origem  fin_conta_bancaria%ROWTYPE;
    aux_rc_destino fin_conta_bancaria%ROWTYPE;
    aux_dt_transf  DATE := TRUNC(NVL(prm_dt_transferencia, SYSDATE));
  BEGIN
    IF NVL(prm_vl_transferencia, 0) <= 0 THEN
      raise_application_error(cns_nr_erro_transferencia, 'O valor da transferência deve ser maior que zero.');
    END IF;

    IF prm_cd_conta_origem = prm_cd_conta_destino THEN
      raise_application_error(cns_nr_erro_transferencia, 'Conta de origem e destino devem ser diferentes.');
    END IF;

    aux_rc_origem  := f_busca_conta(prm_cd_conta_origem);
    aux_rc_destino := f_busca_conta(prm_cd_conta_destino);

    IF aux_rc_origem.cd_empresa <> prm_cd_empresa OR aux_rc_destino.cd_empresa <> prm_cd_empresa THEN
      raise_application_error(cns_nr_erro_transferencia,
        'As duas contas devem pertencer à empresa informada.');
    END IF;

    INSERT INTO fin_transferencia (
      cd_empresa, cd_estabelecimento, cd_conta_origem, cd_conta_destino,
      dt_transferencia, vl_transferencia, ds_historico, dm_situacao
    ) VALUES (
      prm_cd_empresa, prm_cd_estabelecimento, prm_cd_conta_origem, prm_cd_conta_destino,
      aux_dt_transf, prm_vl_transferencia, SUBSTR(prm_ds_historico, 1, 200), cns_dm_efetivada
    )
    RETURNING cd_transferencia INTO prm_cd_transferencia;

    p_grava_movimento(
      prm_cd_conta_bancaria => prm_cd_conta_origem,
      prm_dt_movimento      => aux_dt_transf,
      prm_dm_tipo           => cns_dm_mov_saida,
      prm_vl_movimento      => prm_vl_transferencia,
      prm_dm_origem         => cns_dm_origem_transf,
      prm_cd_transferencia  => prm_cd_transferencia,
      prm_ds_historico      => NVL(prm_ds_historico, 'Transferência para ' || aux_rc_destino.ds_conta)
    );

    p_grava_movimento(
      prm_cd_conta_bancaria => prm_cd_conta_destino,
      prm_dt_movimento      => aux_dt_transf,
      prm_dm_tipo           => cns_dm_mov_entrada,
      prm_vl_movimento      => prm_vl_transferencia,
      prm_dm_origem         => cns_dm_origem_transf,
      prm_cd_transferencia  => prm_cd_transferencia,
      prm_ds_historico      => NVL(prm_ds_historico, 'Transferência de ' || aux_rc_origem.ds_conta)
    );
  END p_transfere_entre_contas;

  PROCEDURE p_estorna_transferencia (
    prm_cd_transferencia IN NUMBER
  ) IS
    CURSOR cur_transferencia (prm_cd_chave NUMBER) IS
      SELECT dm_situacao
        FROM fin_transferencia
       WHERE cd_transferencia = prm_cd_chave
         FOR UPDATE;
    CURSOR cur_movimento (prm_cd_chave NUMBER) IS
      SELECT cd_conta_bancaria, dm_tipo, vl_movimento
        FROM fin_movimento
       WHERE cd_transferencia = prm_cd_chave
         AND dm_origem = cns_dm_origem_transf;
    aux_rc_transferencia cur_transferencia%ROWTYPE;
    aux_nr_conciliado    NUMBER;
  BEGIN
    OPEN cur_transferencia (prm_cd_transferencia);
    FETCH cur_transferencia INTO aux_rc_transferencia;
    IF cur_transferencia%NOTFOUND THEN
      CLOSE cur_transferencia;
      raise_application_error(cns_nr_erro_transferencia,
        'Transferência ' || prm_cd_transferencia || ' não encontrada.');
    END IF;

    IF aux_rc_transferencia.dm_situacao = cns_dm_estornada THEN
      CLOSE cur_transferencia;
      raise_application_error(cns_nr_erro_transferencia,
        'Transferência ' || prm_cd_transferencia || ' já foi estornada.');
    END IF;

    SELECT COUNT(*)
      INTO aux_nr_conciliado
      FROM fin_movimento
     WHERE cd_transferencia = prm_cd_transferencia
       AND dm_conciliado = cns_dm_sim;
    IF aux_nr_conciliado > 0 THEN
      CLOSE cur_transferencia;
      raise_application_error(cns_nr_erro_transferencia,
        'Transferência já conciliada com o extrato; desfaça a conciliação antes de estornar.');
    END IF;

    FOR aux_rc_movimento IN cur_movimento (prm_cd_transferencia) LOOP
      p_grava_movimento(
        prm_cd_conta_bancaria => aux_rc_movimento.cd_conta_bancaria,
        prm_dt_movimento      => TRUNC(SYSDATE),
        prm_dm_tipo           => CASE aux_rc_movimento.dm_tipo
                                   WHEN cns_dm_mov_entrada THEN cns_dm_mov_saida
                                   ELSE cns_dm_mov_entrada END,
        prm_vl_movimento      => aux_rc_movimento.vl_movimento,
        prm_dm_origem         => cns_dm_origem_transf,
        prm_cd_transferencia  => prm_cd_transferencia,
        prm_ds_historico      => 'Estorno da transferência ' || prm_cd_transferencia,
        prm_dm_exige_ativa    => cns_dm_nao
      );
    END LOOP;

    UPDATE fin_transferencia
       SET dm_situacao = cns_dm_estornada
     WHERE CURRENT OF cur_transferencia;
    CLOSE cur_transferencia;
  END p_estorna_transferencia;

  ------------------------------------------------------------------
  -- UNIFICAÇÃO DE TÍTULOS
  ------------------------------------------------------------------

  PROCEDURE p_unifica_titulos (
    prm_cd_empresa             IN  NUMBER,
    prm_cd_estabelecimento     IN  NUMBER,
    prm_vt_cd_titulo           IN  typ_vt_cd_titulo,
    prm_cd_unificacao          OUT NUMBER,
    prm_dt_unificacao          IN  DATE     DEFAULT TRUNC(SYSDATE),
    prm_cd_condicao_pagamento  IN  NUMBER   DEFAULT NULL,
    prm_qt_parcelas            IN  NUMBER   DEFAULT 1,
    prm_dt_primeiro_vencimento IN  DATE     DEFAULT NULL,
    prm_cd_forma_pagamento     IN  NUMBER   DEFAULT NULL,
    prm_dm_calcula_encargos    IN  VARCHAR2 DEFAULT cns_dm_sim,
    prm_vl_desconto            IN  NUMBER   DEFAULT 0,
    prm_ds_observacao          IN  VARCHAR2 DEFAULT NULL
  ) IS
    TYPE typ_vt_valor    IS TABLE OF NUMBER      INDEX BY PLS_INTEGER;
    TYPE typ_vt_situacao IS TABLE OF VARCHAR2(1) INDEX BY PLS_INTEGER;
    TYPE typ_vt_visto    IS TABLE OF BOOLEAN     INDEX BY PLS_INTEGER;

    CURSOR cur_titulo (prm_cd_chave NUMBER) IS
      SELECT cd_titulo, cd_empresa, dm_tipo, cd_pessoa, dm_situacao, vl_saldo,
             cd_plano_conta, cd_centro_custo
        FROM fin_titulo
       WHERE cd_titulo = prm_cd_chave
         FOR UPDATE;

    aux_rc_titulo          cur_titulo%ROWTYPE;
    aux_rc_primeiro        cur_titulo%ROWTYPE;
    aux_rc_encargos        typ_rc_encargos;
    aux_vt_parcela         typ_vt_parcela;
    aux_vt_titulo          typ_vt_cd_titulo;   -- cópia densa da lista recebida
    aux_vt_saldo           typ_vt_valor;
    aux_vt_juros           typ_vt_valor;
    aux_vt_multa           typ_vt_valor;
    aux_vt_situacao        typ_vt_situacao;
    aux_vt_visto           typ_vt_visto;
    aux_nr_pos             PLS_INTEGER := 0;
    aux_nr_idx             PLS_INTEGER;
    aux_vl_total_origem    NUMBER := 0;
    aux_vl_juros           NUMBER := 0;
    aux_vl_multa           NUMBER := 0;
    aux_vl_desconto        NUMBER := NVL(prm_vl_desconto, 0);
    aux_vl_total_unif      NUMBER;
    aux_dt_unificacao      DATE   := TRUNC(NVL(prm_dt_unificacao, SYSDATE));
    aux_dt_primeiro_venc   DATE;
    aux_cd_titulo          NUMBER;
  BEGIN
    -- 1) valida a lista e trava os títulos
    aux_nr_idx := prm_vt_cd_titulo.FIRST;
    WHILE aux_nr_idx IS NOT NULL LOOP
      IF aux_vt_visto.EXISTS(prm_vt_cd_titulo(aux_nr_idx)) THEN
        raise_application_error(cns_nr_erro_unificacao,
          'Título ' || prm_vt_cd_titulo(aux_nr_idx) || ' informado mais de uma vez.');
      END IF;
      aux_vt_visto(prm_vt_cd_titulo(aux_nr_idx)) := TRUE;
      aux_nr_pos := aux_nr_pos + 1;
      aux_vt_titulo(aux_nr_pos) := prm_vt_cd_titulo(aux_nr_idx);
      aux_nr_idx := prm_vt_cd_titulo.NEXT(aux_nr_idx);
    END LOOP;

    IF aux_nr_pos < cns_nr_min_titulos_unif THEN
      raise_application_error(cns_nr_erro_unificacao,
        'Informe pelo menos ' || cns_nr_min_titulos_unif || ' título(s) para unificar.');
    END IF;

    IF aux_vl_desconto < 0 THEN
      raise_application_error(cns_nr_erro_param, 'O desconto não pode ser negativo.');
    END IF;

    FOR aux_nr_i IN 1 .. aux_nr_pos LOOP
      OPEN cur_titulo (aux_vt_titulo(aux_nr_i));
      FETCH cur_titulo INTO aux_rc_titulo;
      IF cur_titulo%NOTFOUND THEN
        CLOSE cur_titulo;
        raise_application_error(cns_nr_erro_titulo,
          'Título ' || aux_vt_titulo(aux_nr_i) || ' não encontrado.');
      END IF;
      CLOSE cur_titulo;

      IF aux_nr_i = 1 THEN
        aux_rc_primeiro := aux_rc_titulo;
      END IF;

      IF aux_rc_titulo.cd_empresa <> prm_cd_empresa THEN
        raise_application_error(cns_nr_erro_unificacao,
          'Título ' || aux_rc_titulo.cd_titulo || ' pertence a outra empresa.');
      END IF;

      IF aux_rc_titulo.dm_tipo <> aux_rc_primeiro.dm_tipo
         OR aux_rc_titulo.cd_pessoa <> aux_rc_primeiro.cd_pessoa THEN
        raise_application_error(cns_nr_erro_unificacao,
          'Todos os títulos devem ser do mesmo tipo e da mesma pessoa.');
      END IF;

      IF aux_rc_titulo.dm_situacao NOT IN (cns_dm_sit_aberto, cns_dm_sit_parcial)
         OR aux_rc_titulo.vl_saldo <= 0 THEN
        raise_application_error(cns_nr_erro_unificacao,
          'Título ' || aux_rc_titulo.cd_titulo || ' não está em aberto.');
      END IF;

      aux_vt_saldo(aux_nr_i)    := aux_rc_titulo.vl_saldo;
      aux_vt_situacao(aux_nr_i) := aux_rc_titulo.dm_situacao;

      IF prm_dm_calcula_encargos = cns_dm_sim THEN
        aux_rc_encargos := f_calcula_encargos_titulo(aux_rc_titulo.cd_titulo, aux_dt_unificacao);
        aux_vt_juros(aux_nr_i) := aux_rc_encargos.vl_juros;
        aux_vt_multa(aux_nr_i) := aux_rc_encargos.vl_multa;
      ELSE
        aux_vt_juros(aux_nr_i) := 0;
        aux_vt_multa(aux_nr_i) := 0;
      END IF;

      aux_vl_total_origem := aux_vl_total_origem + aux_vt_saldo(aux_nr_i);
      aux_vl_juros        := aux_vl_juros + aux_vt_juros(aux_nr_i);
      aux_vl_multa        := aux_vl_multa + aux_vt_multa(aux_nr_i);
    END LOOP;

    aux_vl_total_unif := aux_vl_total_origem + aux_vl_juros + aux_vl_multa - aux_vl_desconto;
    IF aux_vl_total_unif <= 0 THEN
      raise_application_error(cns_nr_erro_unificacao,
        'O desconto não pode ser maior ou igual ao total a unificar.');
    END IF;

    -- 2) parcelas dos novos títulos
    IF prm_cd_condicao_pagamento IS NOT NULL THEN
      aux_vt_parcela := f_gera_parcelas(prm_cd_condicao_pagamento, aux_vl_total_unif, aux_dt_unificacao);
    ELSE
      aux_vt_parcela := f_gera_parcelas_mensais(prm_qt_parcelas, aux_vl_total_unif, prm_dt_primeiro_vencimento);
    END IF;
    aux_dt_primeiro_venc := aux_vt_parcela(aux_vt_parcela.FIRST).dt_vencimento;

    -- 3) cabeçalho da unificação
    INSERT INTO fin_unificacao (
      cd_empresa, cd_estabelecimento, dm_tipo, cd_pessoa, dt_unificacao,
      vl_total_origem, vl_juros, vl_multa, vl_desconto,
      cd_condicao_pagamento, qt_parcelas, dt_primeiro_vencimento, cd_forma_pagamento,
      dm_situacao, ds_observacao
    ) VALUES (
      prm_cd_empresa, prm_cd_estabelecimento, aux_rc_primeiro.dm_tipo, aux_rc_primeiro.cd_pessoa,
      aux_dt_unificacao, aux_vl_total_origem, aux_vl_juros, aux_vl_multa, aux_vl_desconto,
      prm_cd_condicao_pagamento, prm_qt_parcelas, aux_dt_primeiro_venc, prm_cd_forma_pagamento,
      cns_dm_efetivada, prm_ds_observacao
    )
    RETURNING cd_unificacao INTO prm_cd_unificacao;

    -- 4) títulos de origem: registra o saldo e baixa por unificação (saldo 0, situação N)
    FOR aux_nr_i IN 1 .. aux_nr_pos LOOP
      INSERT INTO fin_unificacao_titulo (
        cd_unificacao, cd_titulo, vl_saldo_origem, vl_juros, vl_multa, vl_desconto,
        dm_situacao_anterior
      ) VALUES (
        prm_cd_unificacao, aux_vt_titulo(aux_nr_i), aux_vt_saldo(aux_nr_i),
        aux_vt_juros(aux_nr_i), aux_vt_multa(aux_nr_i), 0, aux_vt_situacao(aux_nr_i)
      );

      UPDATE fin_titulo
         SET vl_saldo    = 0,
             dm_situacao = cns_dm_sit_unificado
       WHERE cd_titulo = aux_vt_titulo(aux_nr_i);
    END LOOP;

    -- 5) novos títulos (plano de contas e centro de custo do primeiro título)
    FOR aux_nr_i IN aux_vt_parcela.FIRST .. aux_vt_parcela.LAST LOOP
      aux_cd_titulo := NULL;
      p_salva_titulo(
        prm_cd_titulo          => aux_cd_titulo,
        prm_cd_empresa         => prm_cd_empresa,
        prm_cd_estabelecimento => prm_cd_estabelecimento,
        prm_dm_tipo            => aux_rc_primeiro.dm_tipo,
        prm_cd_pessoa          => aux_rc_primeiro.cd_pessoa,
        prm_nr_documento       => 'UNI-' || prm_cd_unificacao,
        prm_dt_emissao         => aux_dt_unificacao,
        prm_dt_vencimento      => GREATEST(aux_vt_parcela(aux_nr_i).dt_vencimento, aux_dt_unificacao),
        prm_vl_original        => aux_vt_parcela(aux_nr_i).vl_parcela,
        prm_nr_parcela         => aux_vt_parcela(aux_nr_i).nr_parcela,
        prm_qt_parcelas        => aux_vt_parcela.COUNT,
        prm_cd_forma_pagamento => prm_cd_forma_pagamento,
        prm_cd_plano_conta     => aux_rc_primeiro.cd_plano_conta,
        prm_cd_centro_custo    => aux_rc_primeiro.cd_centro_custo,
        prm_ds_historico       => 'Unificação nº ' || prm_cd_unificacao,
        prm_dm_origem          => cns_dm_origem_unificacao,
        prm_nr_origem          => prm_cd_unificacao,
        prm_cd_unificacao      => prm_cd_unificacao
      );
    END LOOP;
  END p_unifica_titulos;

  PROCEDURE p_unifica_titulos (
    prm_cd_empresa             IN  NUMBER,
    prm_cd_estabelecimento     IN  NUMBER,
    prm_ds_cd_titulos          IN  VARCHAR2,
    prm_cd_unificacao          OUT NUMBER,
    prm_dt_unificacao          IN  DATE     DEFAULT TRUNC(SYSDATE),
    prm_cd_condicao_pagamento  IN  NUMBER   DEFAULT NULL,
    prm_qt_parcelas            IN  NUMBER   DEFAULT 1,
    prm_dt_primeiro_vencimento IN  DATE     DEFAULT NULL,
    prm_cd_forma_pagamento     IN  NUMBER   DEFAULT NULL,
    prm_dm_calcula_encargos    IN  VARCHAR2 DEFAULT cns_dm_sim,
    prm_vl_desconto            IN  NUMBER   DEFAULT 0,
    prm_ds_observacao          IN  VARCHAR2 DEFAULT NULL
  ) IS
  BEGIN
    p_unifica_titulos(
      prm_cd_empresa             => prm_cd_empresa,
      prm_cd_estabelecimento     => prm_cd_estabelecimento,
      prm_vt_cd_titulo           => f_converte_lista(prm_ds_cd_titulos),
      prm_cd_unificacao          => prm_cd_unificacao,
      prm_dt_unificacao          => prm_dt_unificacao,
      prm_cd_condicao_pagamento  => prm_cd_condicao_pagamento,
      prm_qt_parcelas            => prm_qt_parcelas,
      prm_dt_primeiro_vencimento => prm_dt_primeiro_vencimento,
      prm_cd_forma_pagamento     => prm_cd_forma_pagamento,
      prm_dm_calcula_encargos    => prm_dm_calcula_encargos,
      prm_vl_desconto            => prm_vl_desconto,
      prm_ds_observacao          => prm_ds_observacao
    );
  END p_unifica_titulos;

  PROCEDURE p_estorna_unificacao (
    prm_cd_unificacao IN NUMBER,
    prm_ds_motivo     IN VARCHAR2 DEFAULT NULL
  ) IS
    CURSOR cur_unificacao (prm_cd_chave NUMBER) IS
      SELECT dm_situacao
        FROM fin_unificacao
       WHERE cd_unificacao = prm_cd_chave
         FOR UPDATE;
    CURSOR cur_titulo_gerado (prm_cd_chave NUMBER) IS
      SELECT cd_titulo, nr_documento, nr_parcela, dm_situacao, vl_pago
        FROM fin_titulo
       WHERE cd_unificacao = prm_cd_chave
         FOR UPDATE;
    CURSOR cur_titulo_origem (prm_cd_chave NUMBER) IS
      SELECT cd_titulo, vl_saldo_origem, dm_situacao_anterior
        FROM fin_unificacao_titulo
       WHERE cd_unificacao = prm_cd_chave;
    aux_rc_unificacao cur_unificacao%ROWTYPE;
  BEGIN
    OPEN cur_unificacao (prm_cd_unificacao);
    FETCH cur_unificacao INTO aux_rc_unificacao;
    IF cur_unificacao%NOTFOUND THEN
      CLOSE cur_unificacao;
      raise_application_error(cns_nr_erro_unificacao,
        'Unificação ' || prm_cd_unificacao || ' não encontrada.');
    END IF;
    CLOSE cur_unificacao;

    IF aux_rc_unificacao.dm_situacao = cns_dm_estornada THEN
      raise_application_error(cns_nr_erro_unificacao,
        'Unificação ' || prm_cd_unificacao || ' já foi estornada.');
    END IF;

    -- os títulos gerados não podem ter baixa
    FOR aux_rc_gerado IN cur_titulo_gerado (prm_cd_unificacao) LOOP
      IF aux_rc_gerado.vl_pago <> 0
         OR aux_rc_gerado.dm_situacao NOT IN (cns_dm_sit_aberto, cns_dm_sit_cancelado) THEN
        raise_application_error(cns_nr_erro_unificacao,
          'O título ' || aux_rc_gerado.nr_documento || '/' || aux_rc_gerado.nr_parcela ||
          ' gerado pela unificação já possui baixa; estorne as baixas antes.');
      END IF;
    END LOOP;

    FOR aux_rc_gerado IN cur_titulo_gerado (prm_cd_unificacao) LOOP
      IF aux_rc_gerado.dm_situacao = cns_dm_sit_aberto THEN
        p_cancela_titulo(aux_rc_gerado.cd_titulo, 'Estorno da unificação ' || prm_cd_unificacao);
      END IF;
    END LOOP;

    -- devolve saldo e situação dos títulos originais
    FOR aux_rc_origem IN cur_titulo_origem (prm_cd_unificacao) LOOP
      UPDATE fin_titulo
         SET vl_saldo    = aux_rc_origem.vl_saldo_origem,
             dm_situacao = aux_rc_origem.dm_situacao_anterior
       WHERE cd_titulo   = aux_rc_origem.cd_titulo
         AND dm_situacao = cns_dm_sit_unificado;
    END LOOP;

    UPDATE fin_unificacao
       SET dm_situacao       = cns_dm_estornada,
           dt_estorno        = TRUNC(SYSDATE),
           ds_motivo_estorno = SUBSTR(prm_ds_motivo, 1, 200)
     WHERE cd_unificacao = prm_cd_unificacao;
  END p_estorna_unificacao;

  ------------------------------------------------------------------
  -- CONCILIAÇÃO
  ------------------------------------------------------------------

  PROCEDURE p_concilia_movimento (
    prm_cd_extrato_item IN NUMBER,
    prm_cd_movimento    IN NUMBER
  ) IS
    CURSOR cur_item (prm_cd_chave NUMBER) IS
      SELECT i.cd_movimento, i.vl_lancamento, e.cd_conta_bancaria
        FROM fin_extrato_item i
        JOIN fin_extrato e ON e.cd_extrato = i.cd_extrato
       WHERE i.cd_extrato_item = prm_cd_chave
         FOR UPDATE OF i.cd_movimento;
    CURSOR cur_movimento (prm_cd_chave NUMBER) IS
      SELECT cd_conta_bancaria, dm_tipo, vl_movimento, dm_conciliado
        FROM fin_movimento
       WHERE cd_movimento = prm_cd_chave
         FOR UPDATE;
    aux_rc_item       cur_item%ROWTYPE;
    aux_rc_movimento  cur_movimento%ROWTYPE;
  BEGIN
    OPEN cur_item (prm_cd_extrato_item);
    FETCH cur_item INTO aux_rc_item;
    IF cur_item%NOTFOUND THEN
      CLOSE cur_item;
      raise_application_error(cns_nr_erro_conciliacao,
        'Item de extrato ' || prm_cd_extrato_item || ' não encontrado.');
    END IF;
    CLOSE cur_item;

    OPEN cur_movimento (prm_cd_movimento);
    FETCH cur_movimento INTO aux_rc_movimento;
    IF cur_movimento%NOTFOUND THEN
      CLOSE cur_movimento;
      raise_application_error(cns_nr_erro_conciliacao,
        'Movimento ' || prm_cd_movimento || ' não encontrado.');
    END IF;
    CLOSE cur_movimento;

    IF aux_rc_item.cd_movimento IS NOT NULL THEN
      raise_application_error(cns_nr_erro_conciliacao, 'O item do extrato já está conciliado.');
    END IF;

    IF aux_rc_movimento.dm_conciliado = cns_dm_sim THEN
      raise_application_error(cns_nr_erro_conciliacao, 'O movimento já está conciliado.');
    END IF;

    IF aux_rc_movimento.cd_conta_bancaria <> aux_rc_item.cd_conta_bancaria THEN
      raise_application_error(cns_nr_erro_conciliacao, 'Extrato e movimento são de contas diferentes.');
    END IF;

    IF (aux_rc_item.vl_lancamento > 0 AND aux_rc_movimento.dm_tipo <> cns_dm_mov_entrada)
       OR (aux_rc_item.vl_lancamento < 0 AND aux_rc_movimento.dm_tipo <> cns_dm_mov_saida)
       OR ABS(aux_rc_item.vl_lancamento) <> aux_rc_movimento.vl_movimento THEN
      raise_application_error(cns_nr_erro_conciliacao,
        'Valor ou sentido do item do extrato diferente do movimento.');
    END IF;

    UPDATE fin_extrato_item
       SET cd_movimento   = prm_cd_movimento,
           dt_conciliacao = TRUNC(SYSDATE)
     WHERE cd_extrato_item = prm_cd_extrato_item;

    UPDATE fin_movimento
       SET dm_conciliado = cns_dm_sim
     WHERE cd_movimento = prm_cd_movimento;
  END p_concilia_movimento;

  PROCEDURE p_desconcilia_movimento (
    prm_cd_extrato_item IN NUMBER
  ) IS
    aux_cd_movimento NUMBER;
  BEGIN
    BEGIN
      SELECT cd_movimento
        INTO aux_cd_movimento
        FROM fin_extrato_item
       WHERE cd_extrato_item = prm_cd_extrato_item
         FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        raise_application_error(cns_nr_erro_conciliacao,
          'Item de extrato ' || prm_cd_extrato_item || ' não encontrado.');
    END;

    IF aux_cd_movimento IS NULL THEN
      raise_application_error(cns_nr_erro_conciliacao, 'O item do extrato não está conciliado.');
    END IF;

    UPDATE fin_movimento
       SET dm_conciliado = cns_dm_nao
     WHERE cd_movimento = aux_cd_movimento;

    UPDATE fin_extrato_item
       SET cd_movimento   = NULL,
           dt_conciliacao = NULL
     WHERE cd_extrato_item = prm_cd_extrato_item;
  END p_desconcilia_movimento;
  
  procedure p_salvar_form_pag_condicao(prm_cd_condicao fin_condicao_pagamento_forma.cd_condicao_pagamento%type,
                                       prm_cd_forma    fin_condicao_pagamento_forma.cd_forma_pagamento%type,
                                       prm_nr_ordem    fin_condicao_pagamento_forma.nr_ordem%type)
    is
      aux_nr_cont pls_integer;
    begin
      select count(1)
        into aux_nr_cont
        from fin_condicao_pagamento_forma fcpf
       where fcpf.cd_condicao_pagamento = prm_cd_condicao
         and fcpf.cd_forma_pagamento    = prm_cd_forma;
    
      if nvl(aux_nr_cont, 0) = 1 then
        update fin_condicao_pagamento_forma fcpf
           set fcpf.nr_ordem = prm_nr_ordem
         where fcpf.cd_condicao_pagamento = prm_cd_condicao
           and fcpf.cd_forma_pagamento    = prm_cd_forma;
      else
        insert
          into fin_condicao_pagamento_forma
              (cd_condicao_pagamento,
               cd_forma_pagamento,
               nr_ordem)
        values(prm_cd_condicao,
               prm_cd_forma,
               prm_nr_ordem);
      end if;
      
    end p_salvar_form_pag_condicao;

END k_financeiro;
/
