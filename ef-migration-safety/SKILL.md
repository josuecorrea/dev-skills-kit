---
name: ef-migration-safety
description: Regras para criar e revisar migrations de banco relacional com segurança (expand/contract, isolamento, índices, backfill, reversibilidade), em qualquer ORM ou ferramenta (EF Core, Alembic, Flyway, Liquibase, golang-migrate, sqlx, Diesel, etc.). Use sempre que uma tarefa tocar o esquema do banco.
user-invocable: false
---

# Migrations seguras (banco relacional)

Aplica-se quando o projeto usa migrations de banco. Os exemplos são de EF Core e PostgreSQL; use o equivalente do seu ORM e banco.

Qualquer migration torna a tarefa **RISK: HIGH**.

## Regras
1. **Nunca edite uma migration já presente na `main`.** Crie outra. (O hook `protect-files.sh` bloqueia isso.)
2. **Expand/contract.** Em uma release adicione (coluna nullable, tabela nova); só em outra release remova ou torne obrigatório. Nunca `DROP COLUMN`, `DROP TABLE` ou renomear coluna na mesma release que o código que ainda a usa.
3. **Coluna NOT NULL em tabela existente**: adicione nullable, preencha (backfill em lotes), só então aplique NOT NULL numa migration posterior.
4. **Backfill grande em lotes**, fora de uma transação única longa.
5. **Índice em tabela grande**: `CREATE INDEX CONCURRENTLY` (PostgreSQL), executado fora de transação. No EF Core: `migrationBuilder.Sql("...", suppressTransaction: true)`; em outras ferramentas, a opção equivalente do migrator.
6. **Multi-tenant** (só se o projeto é multi-tenant): tabela nova com a coluna de tenant, índice começando por ela e a proteção de isolamento que o projeto já usa (ex.: RLS no PostgreSQL), criada na mesma migration. Sem isso, é BLOCKER.
7. **`Down` funcional**, ou comentário explícito de que a migration é irreversível e por quê.
8. **Locks**: evite `ALTER TABLE` que reescreve a tabela toda; prefira passos que só tomam lock curto.
9. Nenhum comando de aplicação de migration (ex.: `dotnet ef database update`, `alembic upgrade`, `flyway migrate`) contra banco que não seja descartável. Quem aplica migrations em ambiente real é o pipeline.

## Checklist do revisor
- [ ] Existe teste de integração que sobe o banco e aplica a migration?
- [ ] Se multi-tenant: a proteção de isolamento cobre a tabela nova?
- [ ] A versão anterior do código continua funcionando com o esquema novo (deploy sem downtime)?
