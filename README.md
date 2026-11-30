# Sistema de Reserva de Salas e Laboratórios (PostgreSQL)

Banco de dados relacional desenvolvido em **PostgreSQL 16** para gerenciamento de reservas de salas e laboratórios, com controle de conflitos de horário, auditoria automática e regras de negócio aplicadas diretamente no SGBD.

---

## 1. Estrutura do Banco (`sql/01_schema.sql` e `sql/02_triggers.sql`)

* **`usuario`**: armazena alunos e professores (`tipo` restrito via `CHECK` para `'ALUNO'` ou `'PROFESSOR'`).
* **`sala`**: cadastro das salas e laboratórios com capacidade mínima validada (`capacidade > 0`).
* **`recurso`**: catálogo de equipamentos disponíveis (ex.: projetores, computadores).
* **`sala_recurso`**: tabela associativa N:N que vincula salas aos seus respectivos recursos e quantidades.
* **`reserva`**: registra as reservas usando o tipo `TSTZRANGE` para o intervalo de tempo, `ENUM` (`'ATIVA'`, `'CANCELADA'`) para o estado e a constraint `EXCLUDE USING gist` para impedir sobreposição de horários na mesma sala.
* **`log_reserva`**: tabela de auditoria alimentada automaticamente por trigger sempre que uma reserva é criada ou alterada.

### Regras Implementadas no Banco
* **Integridade Referencial**: `ON DELETE RESTRICT` em `reserva` (impede excluir usuários ou salas com histórico de reservas) e `ON DELETE CASCADE` em `sala_recurso` e `log_reserva`.
* **Bloqueio de Conflito de Horário**: constraint `sem_conflito` (`EXCLUDE USING gist` com `btree_gist`) impedindo duas reservas `'ATIVA'` na mesma sala (`id_sala WITH =`) com intervalos que se cruzam (`periodo WITH &&`).
* **Auditoria Automática (`trg_log_reserva`)**: trigger `AFTER INSERT OR UPDATE` que registra a operação (`TG_OP`) e o status na `log_reserva`.
* **Limite de Reservas (`trg_limite_reservas`)**: trigger `BEFORE INSERT` que bloqueia o cadastro caso o usuário já possua 3 reservas ativas futuras (`RAISE EXCEPTION`).

---

## 2. Normalização (3ª Forma Normal - 3FN)

O esquema encontra-se na **3ª Forma Normal (3FN)**:

1. **1ª Forma Normal (1FN)**: todos os atributos são atômicos e não há grupos repetitivos ou listas multivaloradas em uma mesma coluna. Os equipamentos de uma sala foram separados na tabela associativa `sala_recurso`, e o intervalo de tempo é representado nativamente pelo tipo `TSTZRANGE`.
2. **2ª Forma Normal (2FN)**: não existem dependências parciais em chaves compostas. As tabelas `usuario`, `sala`, `recurso`, `reserva` e `log_reserva` possuem chave primária simples (`SERIAL`). A única tabela com chave primária composta é `sala_recurso (id_sala, id_recurso)`, cujo único atributo não-chave (`quantidade`) depende integralmente de ambos os identificadores.
3. **3ª Forma Normal (3FN)**: não há dependências transitivas entre atributos não-chave. Dados cadastrais de usuários (`nome`, `email`, `tipo`) e de salas (`nome`, `capacidade`) ficam isolados em suas próprias entidades, sendo referenciados em `reserva` apenas pelas chaves estrangeiras `id_usuario` e `id_sala`.

---

## 3. Teste de Concorrência (Sessões Simultâneas)

Para validar o isolamento e o bloqueio de conflitos em acessos simultâneos, foram abertos **dois terminais `psql`** conectados ao banco `reservas` executando transações concorrentes para o mesmo horário (`[2026-12-20 10:00, 2026-12-20 12:00)`) na mesma sala (`id_sala = 1`):

### Terminal 1 (Inicia a transação sem confirmar)
```sql
BEGIN;
INSERT INTO reserva (id_usuario, id_sala, periodo)
VALUES (1, 1, '[2026-12-20 10:00, 2026-12-20 12:00)');
-- Saída: INSERT 0 1 (transação permanece aberta aguardando COMMIT)