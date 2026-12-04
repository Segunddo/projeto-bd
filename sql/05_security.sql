-- Cria o usuário restrito que a aplicação/shell vai usar para conectar
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_user') THEN
        CREATE ROLE app_user LOGIN PASSWORD '123';
    END IF;
END
$$;

-- Bloqueia acesso direto às tabelas físicas (impede burlar regras ou apagar logs)
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM app_user;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM app_user;

-- Libera leitura apenas nas Views de consulta
GRANT SELECT ON v_agenda_dia, v_reservas_usuario, mv_ocupacao_mensal TO app_user;

-- Libera execução apenas nas Funções da API (que rodam com SECURITY DEFINER)
GRANT EXECUTE ON FUNCTION 
    criar_reserva(INT, INT, TIMESTAMPTZ, TIMESTAMPTZ, INT),
    cancelar_reserva(INT, INT),
    taxa_ocupacao(INT, DATE),
    atualizar_ocupacao()
TO app_user;