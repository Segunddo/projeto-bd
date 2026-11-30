CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TYPE status_reserva AS ENUM ('ATIVA', 'CANCELADA');

CREATE TABLE usuario (
    id_usuario SERIAL PRIMARY KEY, -- SERIAL já vai preenchendo os próximos ID seguindo a sequencia sem precisar informar valor
    nome VARCHAR(100) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    tipo VARCHAR(100) NOT NULL CHECK (tipo IN ('ALUNO', 'PROFESSOR'))
);

CREATE TABLE sala (
    id_sala SERIAL PRIMARY KEY,
    nome VARCHAR(50) NOT NULL UNIQUE,
    capacidade INT NOT NULL CHECK (capacidade > 0)
);

CREATE TABLE recurso (
    id_recurso SERIAL PRIMARY KEY,
    noem VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE sala_recurso (
    id_sala INT REFERENCES sala(id_sala) ON DELETE CASCADE, -- Apaga em cascata caso uma sala seja apagada
    id_recurso INT REFERENCES recurso(id_recurso) ON DELETE CASCADE,
    quantidade INT NOT NULL CHECK (quantidade > 0),
    PRIMARY KEY (id_sala, id_recurso)
);

CREATE TABLE reserva (
    id_reserva SERIAL PRIMARY KEY,
    id_usuario INT NOT NULL REFERENCES usuario(id_usuario) ON DELETE RESTRICT, -- Para que quando apagarem o usuário não perca o histórico de quem usou a sala
    id_sala INT NOT NULL REFERENCES sala(id_sala) ON DELETE RESTRICT,
    periodo TSTZRANGE NOT NULL, -- Pra não ter que por um data_inicio e data_fim
    status status_reserva NOT NULL DEFAULT 'ATIVA',
    CONSTRAINT sem_conflito EXCLUDE USING gist (
        id_sala WITH =, -- Verifica se o ID é igual
        periodo WITH && -- Verifica se o período do intervalo bate
    ) WHERE (status = 'ATIVA')
);

CREATE TABLE log_reserva (
    id_log SERIAL PRIMARY KEY,
    id_reserva INT NOT NULL REFERENCES reserva(id_reserva) ON DELETE CASCADE,
    acao VARCHAR(20) NOT NULL,
    data_hora TIMESTAMPTZ DEFAULT NOW()
);