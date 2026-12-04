CREATE OR REPLACE FUNCTION fn_log_reserva()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO log_reserva (id_reserva, acao)
    VALUES (NEW.id_reserva, TG_OP || ' - ' || NEW.status);
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;


CREATE TRIGGER trg_log_reserva
AFTER INSERT OR UPDATE ON reserva
FOR EACH ROW
EXECUTE FUNCTION fn_log_reserva();

------------------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION fn_limite_reservas()
RETURNS TRIGGER AS $$
DECLARE
    total INT;
BEGIN
    -- Conta quantas reservas ativas futuras esse usuário já tem
    SELECT COUNT(*) INTO total
    FROM reserva
    WHERE id_usuario = NEW.id_usuario
      AND status = 'ATIVA'
      AND lower(periodo) > NOW();

    -- Se já tiver 3 ou mais, aborta o INSERT com uma exceção
    IF total >= 3 THEN
        RAISE EXCEPTION 'Limite atingido: usuario ja tem 3 reservas ativas.';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;


CREATE TRIGGER trg_limite_reservas
BEFORE INSERT ON reserva
FOR EACH ROW
EXECUTE FUNCTION fn_limite_reservas();