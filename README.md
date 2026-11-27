# 📚 biblioteca-sql

Banco de dados completo para um **sistema de gerenciamento de biblioteca**, com modelagem relacional, regras de negócio implementadas em **triggers**, **views** e consultas analíticas com **CTEs** e **funções de janela**.

![SQL](https://img.shields.io/badge/SQL-SQLite-003B57?style=for-the-badge&logo=sqlite&logoColor=white)
![Triggers](https://img.shields.io/badge/regras-4%20triggers-a855f7?style=for-the-badge)
![Consultas](https://img.shields.io/badge/relat%C3%B3rios-8%20consultas-22c55e?style=for-the-badge)

## 🗂️ Modelo de dados

```mermaid
erDiagram
    CATEGORIAS ||--o{ LIVROS : classifica
    LIVROS ||--o{ LIVRO_AUTORES : tem
    AUTORES ||--o{ LIVRO_AUTORES : escreve
    LIVROS ||--o{ EXEMPLARES : "possui cópias"
    EXEMPLARES ||--o{ EMPRESTIMOS : "é emprestado em"
    MEMBROS ||--o{ EMPRESTIMOS : faz
    EMPRESTIMOS ||--o| MULTAS : gera

    LIVROS {
        int id PK
        text titulo
        text isbn UK
        int ano
        int categoria_id FK
    }
    EXEMPLARES {
        int id PK
        int livro_id FK
        text estado
    }
    MEMBROS {
        int id PK
        text nome
        text email UK
        text tipo
    }
    EMPRESTIMOS {
        int id PK
        int exemplar_id FK
        int membro_id FK
        text data_emprestimo
        text data_prevista
        text data_devolucao
    }
    MULTAS {
        int id PK
        int emprestimo_id FK
        int dias_atraso
        real valor
        int paga
    }
```

Destaques da modelagem:
- **Livro ≠ exemplar**: o livro é a obra, e o exemplar é a cópia física que é emprestada.
- **N:N entre livros e autores** (ex.: *Algoritmos: Teoria e Prática* tem 4 autores).
- Integridade garantida com `FOREIGN KEY`, `UNIQUE` e `CHECK` (formato de ISBN e e-mail, estados válidos, datas coerentes).
- **Índice parcial** só para empréstimos em aberto, que é a consulta mais frequente.

## ⚙️ Regras de negócio (triggers)

| Trigger | Regra |
|---|---|
| `trg_exemplar_disponivel` | não deixa emprestar um exemplar que já está emprestado |
| `trg_limite_emprestimos` | limite de 3 empréstimos simultâneos (5 para professores) |
| `trg_bloqueio_multa` | membro com multa pendente fica bloqueado |
| `trg_gera_multa` | ao devolver com atraso, cria a multa automaticamente (R$ 1,50/dia) |

## 📊 Relatórios (`sql/03_consultas.sql`)

1. **Ranking dos livros mais emprestados** com `DENSE_RANK()`
2. **Empréstimos em atraso** com multa estimada
3. **Estatísticas por categoria**: média de dias com o livro e taxa de atraso
4. **Evolução mensal** com total acumulado (`SUM() OVER`), média móvel de 3 meses e variação (`LAG()`)
5. **Ranking de membros** e situação financeira (`FILTER`, `CASE`)
6. **Autores mais lidos** usando a relação N:N
7. **Recomendação "quem leu X também leu Y"** com self-join
8. **Acervo parado**: livros nunca emprestados (`NOT EXISTS`)

Exemplo da saída do relatório 4:

```text
┌─────────┬───────┬───────────┬────────────────┬──────────┐
│   mes   │ total │ acumulado │ media_movel_3m │ variacao │
├─────────┼───────┼───────────┼────────────────┼──────────┤
│ 2026-06 │ 11    │ 43        │ 8.0            │ 6        │
│ 2026-07 │ 11    │ 54        │ 9.0            │ 0        │
│ 2026-08 │ 9     │ 63        │ 10.3           │ -2       │
│ 2026-09 │ 10    │ 73        │ 10.0           │ 1        │
│ 2026-10 │ 9     │ 82        │ 9.3            │ -1       │
└─────────┴───────┴───────────┴────────────────┴──────────┘
```

## 🚀 Como rodar

Precisa só do [SQLite](https://sqlite.org/download.html) (`sqlite3`, versão 3.30 ou mais nova).

```bash
git clone https://github.com/Fepe132/biblioteca-sql.git
cd biblioteca-sql

sqlite3 biblioteca.db < sql/01_schema.sql      # cria tabelas, índices, triggers e views
sqlite3 biblioteca.db < sql/02_dados.sql       # carrega dados de exemplo
sqlite3 biblioteca.db < sql/03_consultas.sql   # gera os relatórios
sqlite3 biblioteca.db < sql/04_testes_regras.sql  # testa os triggers (desfaz tudo no final)
```

## 📁 Estrutura

```
biblioteca-sql/
└── sql/
    ├── 01_schema.sql         # tabelas, restrições, índices, triggers e views
    ├── 02_dados.sql          # 17 livros, 40 exemplares, 12 membros, 87 empréstimos
    ├── 03_consultas.sql      # 8 relatórios analíticos
    └── 04_testes_regras.sql  # testes das regras de negócio
```

---

Feito por **Luís Felipe** · [LinkedIn](https://www.linkedin.com/in/felipe-guimar%C3%A3es-449a1723b)
