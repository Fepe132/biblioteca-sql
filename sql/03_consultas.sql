-- =====================================================================
-- Consultas analíticas do sistema de biblioteca
-- Data de referência usada nos relatórios: 2026-11-20
-- =====================================================================

.headers on
.mode box

-- ---------------------------------------------------------------------
-- 1) Ranking dos livros mais emprestados (função de janela DENSE_RANK)
-- ---------------------------------------------------------------------
SELECT '1) Top 10 livros mais emprestados' AS relatorio;

SELECT
    DENSE_RANK() OVER (ORDER BY COUNT(e.id) DESC) AS posicao,
    l.titulo,
    c.nome                                       AS categoria,
    COUNT(e.id)                                  AS emprestimos
FROM livros l
JOIN categorias c  ON c.id = l.categoria_id
JOIN exemplares x  ON x.livro_id = l.id
LEFT JOIN emprestimos e ON e.exemplar_id = x.id
GROUP BY l.id
ORDER BY emprestimos DESC, l.titulo
LIMIT 10;

-- ---------------------------------------------------------------------
-- 2) Empréstimos em atraso hoje, com multa estimada
-- ---------------------------------------------------------------------
SELECT '2) Empréstimos em atraso' AS relatorio;

WITH params AS (SELECT '2026-11-20' AS hoje)
SELECT
    a.membro,
    a.titulo,
    a.data_prevista,
    CAST(julianday(p.hoje) - julianday(a.data_prevista) AS INTEGER)            AS dias_atraso,
    printf('R$ %.2f', 1.50 * (julianday(p.hoje) - julianday(a.data_prevista))) AS multa_estimada
FROM vw_emprestimos_ativos a, params p
WHERE a.data_prevista < p.hoje
ORDER BY dias_atraso DESC;

-- ---------------------------------------------------------------------
-- 3) Desempenho por categoria: total, média de dias com o livro e % de atrasos
-- ---------------------------------------------------------------------
SELECT '3) Estatísticas por categoria' AS relatorio;

SELECT
    c.nome                                                         AS categoria,
    COUNT(e.id)                                                    AS emprestimos,
    ROUND(AVG(julianday(e.data_devolucao) - julianday(e.data_emprestimo)), 1) AS media_dias,
    printf('%.0f%%', 100.0 * SUM(e.data_devolucao > e.data_prevista) / COUNT(e.data_devolucao)) AS taxa_atraso
FROM categorias c
JOIN livros l      ON l.categoria_id = c.id
JOIN exemplares x  ON x.livro_id = l.id
JOIN emprestimos e ON e.exemplar_id = x.id
GROUP BY c.id
ORDER BY emprestimos DESC;

-- ---------------------------------------------------------------------
-- 4) Evolução mensal com acumulado e média móvel de 3 meses
-- ---------------------------------------------------------------------
SELECT '4) Empréstimos por mês' AS relatorio;

WITH mensal AS (
    SELECT strftime('%Y-%m', data_emprestimo) AS mes, COUNT(*) AS total
    FROM emprestimos
    GROUP BY mes
)
SELECT
    mes,
    total,
    SUM(total) OVER (ORDER BY mes)                                          AS acumulado,
    ROUND(AVG(total) OVER (ORDER BY mes ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 1) AS media_movel_3m,
    total - LAG(total) OVER (ORDER BY mes)                                  AS variacao
FROM mensal
ORDER BY mes;

-- ---------------------------------------------------------------------
-- 5) Membros mais ativos e situação financeira
-- ---------------------------------------------------------------------
SELECT '5) Ranking de membros' AS relatorio;

SELECT
    m.nome,
    m.tipo,
    COUNT(DISTINCT e.id)                                       AS emprestimos,
    COUNT(DISTINCT e.id) FILTER (WHERE e.data_devolucao IS NULL) AS em_aberto,
    printf('R$ %.2f', COALESCE(SUM(mu.valor) FILTER (WHERE mu.paga = 0), 0)) AS multas_pendentes,
    CASE
        WHEN SUM(mu.paga = 0) > 0 THEN 'BLOQUEADO'
        ELSE 'ok'
    END                                                        AS situacao
FROM membros m
LEFT JOIN emprestimos e ON e.membro_id = m.id
LEFT JOIN multas mu     ON mu.emprestimo_id = e.id
GROUP BY m.id
ORDER BY emprestimos DESC;

-- ---------------------------------------------------------------------
-- 6) Autores mais lidos (relação N:N livro_autores)
-- ---------------------------------------------------------------------
SELECT '6) Autores mais lidos' AS relatorio;

SELECT
    a.nome                          AS autor,
    COUNT(DISTINCT l.id)            AS livros_no_acervo,
    COUNT(e.id)                     AS emprestimos
FROM autores a
JOIN livro_autores la ON la.autor_id = a.id
JOIN livros l         ON l.id = la.livro_id
JOIN exemplares x     ON x.livro_id = l.id
LEFT JOIN emprestimos e ON e.exemplar_id = x.id
GROUP BY a.id
HAVING COUNT(e.id) > 0
ORDER BY emprestimos DESC
LIMIT 8;

-- ---------------------------------------------------------------------
-- 7) Recomendação: "quem leu este livro também leu..."
--    (self-join para encontrar livros lidos pelos mesmos membros)
-- ---------------------------------------------------------------------
SELECT '7) Quem leu "A Linguagem de Programação C" também leu' AS relatorio;

WITH leituras AS (
    SELECT DISTINCT e.membro_id, x.livro_id
    FROM emprestimos e
    JOIN exemplares x ON x.id = e.exemplar_id
)
SELECT
    l.titulo,
    COUNT(*) AS leitores_em_comum
FROM leituras base
JOIN leituras outra ON outra.membro_id = base.membro_id
                   AND outra.livro_id <> base.livro_id
JOIN livros l       ON l.id = outra.livro_id
WHERE base.livro_id = (SELECT id FROM livros WHERE titulo = 'A Linguagem de Programação C')
GROUP BY l.id
ORDER BY leitores_em_comum DESC, l.titulo
LIMIT 5;

-- ---------------------------------------------------------------------
-- 8) Acervo parado: livros que nunca foram emprestados
-- ---------------------------------------------------------------------
SELECT '8) Livros nunca emprestados' AS relatorio;

SELECT l.titulo, c.nome AS categoria, COUNT(x.id) AS exemplares
FROM livros l
JOIN categorias c ON c.id = l.categoria_id
JOIN exemplares x ON x.livro_id = l.id
WHERE NOT EXISTS (
    SELECT 1 FROM emprestimos e
    JOIN exemplares x2 ON x2.id = e.exemplar_id
    WHERE x2.livro_id = l.id
)
GROUP BY l.id;
