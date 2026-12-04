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

## 3. API, Views e Segurança (`sql/03_functions.sql`, `04_views_indexes.sql` e `security.sql`)

* **Funções da API (`SECURITY DEFINER`)**:
  * `criar_reserva(...)`: valida datas futuras e encapsula o `INSERT`, traduzindo violações de constraints (`exclusion_violation`, `check_violation`, `foreign_key_violation`) em mensagens amigáveis.
  * `cancelar_reserva(id_reserva, id_usuario)`: permite o cancelamento apenas pelo titular da reserva e antes do início do horário agendado.
  * `taxa_ocupacao(id_sala, mes)` e `atualizar_ocupacao()`: calculam o percentual mensal de uso da sala (base de 14h/dia) e atualizam a view materializada.
* **Views e Relatórios**:
  * `v_agenda_dia` e `v_reservas_usuario`: simplificam consultas de horários ativos e histórico por usuário.
  * `mv_ocupacao_mensal`: *Materialized View* agregando total de reservas e horas ocupadas por sala/mês.
* **Controle de Acesso (`security.sql`)**:
  * Criação do papel restrito `app_user` com acesso direto revogado nas tabelas físicas (`REVOKE ALL`) e permissão concedida apenas para leitura nas views (`GRANT SELECT`) e execução das funções (`GRANT EXECUTE`).

---