--criar reserva--
CREATE OR REPLACE FUNCTION criar_reserva(
    p_id_usuario  INT,
    p_id_sala     INT,
    p_inicio      TIMESTAMPTZ,
    p_fim         TIMESTAMPTZ,
    p_qtd_pessoas INT
) RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_id INT;
BEGIN
    IF p_inicio IS NULL OR p_fim IS NULL OR p_fim <= p_inicio THEN
        RAISE EXCEPTION 'Horario invalido: informe inicio e fim, com o fim depois do inicio.';
    END IF;
    IF p_inicio <= NOW() THEN
        RAISE EXCEPTION 'Nao e possivel reservar no passado.';
    END IF;

    INSERT INTO reserva (id_usuario, id_sala, periodo, qtd_pessoas)
    VALUES (p_id_usuario, p_id_sala, tstzrange(p_inicio, p_fim, '[)'), p_qtd_pessoas)
    RETURNING id_reserva INTO v_id;

    RETURN v_id;
EXCEPTION
    WHEN exclusion_violation THEN
        RAISE EXCEPTION 'Conflito de horario: a sala % ja esta reservada nesse periodo.', p_id_sala;
    WHEN check_violation THEN
        RAISE EXCEPTION 'Dados invalidos: verifique o periodo e a quantidade de pessoas (maior que zero).';
    WHEN foreign_key_violation THEN
        RAISE EXCEPTION 'Usuario % ou sala % nao existe.', p_id_usuario, p_id_sala;
    WHEN not_null_violation THEN
        RAISE EXCEPTION 'Todos os parametros sao obrigatorios.';
END;
$$;

--cancelar reserva--

CREATE OR REPLACE FUNCTION cancelar_reserva(p_id_reserva INT, p_id_usuario INT)
RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp
AS $$
BEGIN
    UPDATE reserva
       SET status = 'CANCELADA'
     WHERE id_reserva = p_id_reserva
       AND id_usuario = p_id_usuario
       AND status = 'ATIVA'
       AND lower(periodo) > NOW();

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Reserva % nao pode ser cancelada: nao existe, pertence a outro usuario, ja esta cancelada ou ja comecou.', p_id_reserva;
    END IF;
END; $$;

--Taxa de ocupacao (relatorio)--

CREATE OR REPLACE FUNCTION taxa_ocupacao(p_id_sala INT, p_mes DATE)
RETURNS NUMERIC
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp
AS $$
    SELECT ROUND(
             COALESCE(SUM(EXTRACT(EPOCH FROM upper(periodo) - lower(periodo))), 0) / 3600
             / (EXTRACT(DAY FROM date_trunc('month', p_mes::timestamp) + INTERVAL '1 month - 1 day') * 14) * 100, 2)
    FROM reserva
    WHERE id_sala = p_id_sala
      AND status = 'ATIVA'
      AND lower(periodo) >= date_trunc('month', p_mes::timestamp) AT TIME ZONE 'America/Fortaleza'
      AND lower(periodo) <  (date_trunc('month', p_mes::timestamp) + INTERVAL '1 month') AT TIME ZONE 'America/Fortaleza';
$$;

--VIEWS--

CREATE VIEW v_agenda_dia AS
SELECT r.id_reserva, r.id_sala, s.nome AS sala, u.nome AS usuario,
       (lower(r.periodo) AT TIME ZONE 'America/Fortaleza')::date AS dia,
       lower(r.periodo) AS inicio, upper(r.periodo) AS fim
FROM reserva r
JOIN sala s    ON s.id_sala = r.id_sala
JOIN usuario u ON u.id_usuario = r.id_usuario
WHERE r.status = 'ATIVA';

CREATE VIEW v_reservas_usuario AS
SELECT r.id_usuario, r.id_reserva, s.nome AS sala, r.periodo, r.qtd_pessoas, r.status
FROM reserva r
JOIN sala s ON s.id_sala = r.id_sala;

CREATE MATERIALIZED VIEW mv_ocupacao_mensal AS
SELECT s.id_sala, s.nome AS sala,
       date_trunc('month', lower(r.periodo) AT TIME ZONE 'America/Fortaleza')::date AS mes,
       COUNT(*) AS total_reservas,
       ROUND(SUM(EXTRACT(EPOCH FROM upper(r.periodo) - lower(r.periodo))) / 3600, 2) AS horas_reservadas
FROM reserva r
JOIN sala s ON s.id_sala = r.id_sala
WHERE r.status = 'ATIVA'
GROUP BY s.id_sala, s.nome, 3;

--Atualiza taxa de ocupacao--

CREATE OR REPLACE FUNCTION atualizar_ocupacao() RETURNS VOID
LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp
AS 'REFRESH MATERIALIZED VIEW mv_ocupacao_mensal';
