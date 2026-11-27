-- =====================================================================
-- Sistema de Gerenciamento de Biblioteca - Esquema do banco (SQLite)
-- Autor: Luís Felipe Guimarães Silva
-- =====================================================================

PRAGMA foreign_keys = ON;

DROP VIEW    IF EXISTS vw_emprestimos_ativos;
DROP VIEW    IF EXISTS vw_disponibilidade;
DROP TABLE   IF EXISTS multas;
DROP TABLE   IF EXISTS emprestimos;
DROP TABLE   IF EXISTS exemplares;
DROP TABLE   IF EXISTS livro_autores;
DROP TABLE   IF EXISTS livros;
DROP TABLE   IF EXISTS autores;
DROP TABLE   IF EXISTS categorias;
DROP TABLE   IF EXISTS membros;

-- ---------------------------------------------------------------------
-- Tabelas
-- ---------------------------------------------------------------------

CREATE TABLE categorias (
    id    INTEGER PRIMARY KEY,
    nome  TEXT NOT NULL UNIQUE
);

CREATE TABLE autores (
    id            INTEGER PRIMARY KEY,
    nome          TEXT NOT NULL,
    nacionalidade TEXT
);

CREATE TABLE livros (
    id            INTEGER PRIMARY KEY,
    titulo        TEXT    NOT NULL,
    isbn          TEXT    NOT NULL UNIQUE CHECK (length(isbn) = 13),
    ano           INTEGER CHECK (ano BETWEEN 1450 AND 2100),
    categoria_id  INTEGER NOT NULL REFERENCES categorias(id)
);

-- Relação N:N: um livro pode ter vários autores e vice-versa.
CREATE TABLE livro_autores (
    livro_id  INTEGER NOT NULL REFERENCES livros(id)  ON DELETE CASCADE,
    autor_id  INTEGER NOT NULL REFERENCES autores(id) ON DELETE CASCADE,
    PRIMARY KEY (livro_id, autor_id)
);

-- Cada livro pode ter várias cópias físicas.
CREATE TABLE exemplares (
    id        INTEGER PRIMARY KEY,
    livro_id  INTEGER NOT NULL REFERENCES livros(id) ON DELETE CASCADE,
    estado    TEXT    NOT NULL DEFAULT 'bom'
              CHECK (estado IN ('novo', 'bom', 'desgastado', 'danificado'))
);

CREATE TABLE membros (
    id         INTEGER PRIMARY KEY,
    nome       TEXT NOT NULL,
    email      TEXT NOT NULL UNIQUE CHECK (email LIKE '%_@_%._%'),
    tipo       TEXT NOT NULL DEFAULT 'aluno' CHECK (tipo IN ('aluno', 'professor', 'comunidade')),
    criado_em  TEXT NOT NULL DEFAULT (date('now'))
);

CREATE TABLE emprestimos (
    id              INTEGER PRIMARY KEY,
    exemplar_id     INTEGER NOT NULL REFERENCES exemplares(id),
    membro_id       INTEGER NOT NULL REFERENCES membros(id),
    data_emprestimo TEXT    NOT NULL,
    data_prevista   TEXT    NOT NULL,
    data_devolucao  TEXT,
    CHECK (data_prevista > data_emprestimo),
    CHECK (data_devolucao IS NULL OR data_devolucao >= data_emprestimo)
);

CREATE TABLE multas (
    id             INTEGER PRIMARY KEY,
    emprestimo_id  INTEGER NOT NULL UNIQUE REFERENCES emprestimos(id),
    dias_atraso    INTEGER NOT NULL CHECK (dias_atraso > 0),
    valor          REAL    NOT NULL CHECK (valor > 0),
    paga           INTEGER NOT NULL DEFAULT 0 CHECK (paga IN (0, 1))
);

-- ---------------------------------------------------------------------
-- Índices para as consultas mais comuns
-- ---------------------------------------------------------------------

CREATE INDEX idx_livros_categoria      ON livros(categoria_id);
CREATE INDEX idx_exemplares_livro      ON exemplares(livro_id);
CREATE INDEX idx_emprestimos_membro    ON emprestimos(membro_id);
CREATE INDEX idx_emprestimos_exemplar  ON emprestimos(exemplar_id);
-- Índice parcial: só empréstimos em aberto (consulta mais frequente).
CREATE INDEX idx_emprestimos_abertos   ON emprestimos(exemplar_id) WHERE data_devolucao IS NULL;

-- ---------------------------------------------------------------------
-- Regras de negócio com triggers
-- ---------------------------------------------------------------------

-- Regra 1: um exemplar não pode ser emprestado se já estiver emprestado.
CREATE TRIGGER trg_exemplar_disponivel
BEFORE INSERT ON emprestimos
WHEN EXISTS (
    SELECT 1 FROM emprestimos
    WHERE exemplar_id = NEW.exemplar_id AND data_devolucao IS NULL
)
BEGIN
    SELECT RAISE(ABORT, 'Exemplar já está emprestado');
END;

-- Regra 2: limite de empréstimos simultâneos (aluno/comunidade: 3, professor: 5).
CREATE TRIGGER trg_limite_emprestimos
BEFORE INSERT ON emprestimos
WHEN (
    SELECT COUNT(*) FROM emprestimos
    WHERE membro_id = NEW.membro_id AND data_devolucao IS NULL
) >= (
    SELECT CASE tipo WHEN 'professor' THEN 5 ELSE 3 END FROM membros WHERE id = NEW.membro_id
)
BEGIN
    SELECT RAISE(ABORT, 'Membro atingiu o limite de empréstimos simultâneos');
END;

-- Regra 3: membro com multa em aberto não pode pegar livros.
CREATE TRIGGER trg_bloqueio_multa
BEFORE INSERT ON emprestimos
WHEN EXISTS (
    SELECT 1 FROM multas m
    JOIN emprestimos e ON e.id = m.emprestimo_id
    WHERE e.membro_id = NEW.membro_id AND m.paga = 0
)
BEGIN
    SELECT RAISE(ABORT, 'Membro possui multa pendente');
END;

-- Regra 4: ao registrar uma devolução atrasada, gera multa de R$ 1,50 por dia.
CREATE TRIGGER trg_gera_multa
AFTER UPDATE OF data_devolucao ON emprestimos
WHEN NEW.data_devolucao IS NOT NULL
 AND OLD.data_devolucao IS NULL
 AND NEW.data_devolucao > NEW.data_prevista
BEGIN
    INSERT INTO multas (emprestimo_id, dias_atraso, valor)
    VALUES (
        NEW.id,
        CAST(julianday(NEW.data_devolucao) - julianday(NEW.data_prevista) AS INTEGER),
        ROUND(1.50 * (julianday(NEW.data_devolucao) - julianday(NEW.data_prevista)), 2)
    );
END;

-- ---------------------------------------------------------------------
-- Views
-- ---------------------------------------------------------------------

-- Quantos exemplares de cada livro estão disponíveis agora.
CREATE VIEW vw_disponibilidade AS
SELECT
    l.id,
    l.titulo,
    c.nome                                         AS categoria,
    COUNT(DISTINCT x.id)                           AS total_exemplares,
    COUNT(DISTINCT x.id) - COUNT(DISTINCT e.id)    AS disponiveis
FROM livros l
JOIN categorias c      ON c.id = l.categoria_id
JOIN exemplares x      ON x.livro_id = l.id
LEFT JOIN emprestimos e ON e.exemplar_id = x.id AND e.data_devolucao IS NULL
GROUP BY l.id;

-- Empréstimos em aberto com dados do membro e do livro.
CREATE VIEW vw_emprestimos_ativos AS
SELECT
    e.id              AS emprestimo_id,
    m.nome            AS membro,
    l.titulo,
    e.data_emprestimo,
    e.data_prevista
FROM emprestimos e
JOIN membros    m ON m.id = e.membro_id
JOIN exemplares x ON x.id = e.exemplar_id
JOIN livros     l ON l.id = x.livro_id
WHERE e.data_devolucao IS NULL;
