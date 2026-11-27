-- =====================================================================
-- Testes das regras de negócio (triggers)
-- Rode depois de 01_schema.sql e 02_dados.sql.
-- Tudo roda dentro de uma transação e é desfeito no final (ROLLBACK).
-- =====================================================================

.headers on
.mode box
.bail off

BEGIN TRANSACTION;

-- Teste 1: emprestar um exemplar que já está emprestado deve falhar.
SELECT 'Teste 1: exemplar ocupado -> deve dar erro "Exemplar já está emprestado"' AS teste;
INSERT INTO emprestimos (exemplar_id, membro_id, data_emprestimo, data_prevista)
SELECT exemplar_id, 2, '2026-11-20', '2026-12-04'
FROM emprestimos WHERE data_devolucao IS NULL LIMIT 1;

-- Teste 2: membro com multa pendente não pode pegar livro.
SELECT 'Teste 2: membro com multa -> deve dar erro "Membro possui multa pendente"' AS teste;
INSERT INTO emprestimos (exemplar_id, membro_id, data_emprestimo, data_prevista)
SELECT 1, e.membro_id, '2026-11-20', '2026-12-04'
FROM multas m JOIN emprestimos e ON e.id = m.emprestimo_id
WHERE m.paga = 0 LIMIT 1;

-- Teste 3: devolução atrasada gera multa automaticamente.
SELECT 'Teste 3: devolver com 6 dias de atraso -> multa de R$ 9,00' AS teste;
INSERT INTO emprestimos (id, exemplar_id, membro_id, data_emprestimo, data_prevista)
VALUES (9001, 2, 10, '2026-10-01', '2026-10-15');
UPDATE emprestimos SET data_devolucao = '2026-10-21' WHERE id = 9001;
SELECT emprestimo_id, dias_atraso, printf('R$ %.2f', valor) AS valor FROM multas WHERE emprestimo_id = 9001;

-- Teste 4: limite de 3 empréstimos simultâneos para alunos.
SELECT 'Teste 4: 4º empréstimo de um aluno -> deve dar erro "limite de empréstimos"' AS teste;
INSERT INTO emprestimos (id, exemplar_id, membro_id, data_emprestimo, data_prevista) VALUES
    (9002, 4,  12, '2026-11-20', '2026-12-04'),
    (9003, 9,  12, '2026-11-20', '2026-12-04');
SELECT COUNT(*) AS emprestimos_em_aberto_do_membro_12
FROM emprestimos WHERE membro_id = 12 AND data_devolucao IS NULL;
INSERT INTO emprestimos (exemplar_id, membro_id, data_emprestimo, data_prevista)
VALUES (16, 12, '2026-11-20', '2026-12-04');

-- Teste 5: restrições CHECK.
SELECT 'Teste 5: e-mail inválido -> deve dar erro de CHECK constraint' AS teste;
INSERT INTO membros (nome, email) VALUES ('Teste', 'email-invalido');

ROLLBACK;
