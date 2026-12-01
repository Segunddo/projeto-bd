-- Dados para testar o banco.--

INSERT INTO usuario (nome, email, tipo)
VALUES ('Ana Silva', 'ana@example.com', 'ALUNO');

INSERT INTO sala (nome, capacidade)
VALUES ('Sala 101', 30);

INSERT INTO reserva (id_usuario, id_sala, periodo, qtd_pessoas)
SELECT u.id_usuario,
       s.id_sala,
       tstzrange(NOW() + INTERVAL '1 day', NOW() + INTERVAL '2 days', '[)'),
       10
FROM usuario u
CROSS JOIN sala s
WHERE u.email = 'ana@example.com'
  AND s.nome = 'Sala 101';
