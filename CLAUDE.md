# Contexto do projeto

> Template: ajuste comandos e pastas ao seu repositório. Este arquivo é lido por TODOS os agentes.

## Stack
- .NET 10 / C# 13, ASP.NET Core, CQRS com MediatR, EF Core + PostgreSQL, Redis, Kafka (Confluent.Kafka direto, sem MassTransit)
- Multi-tenant em duas camadas, sempre as duas: Global Query Filter (EF Core) + RLS no Postgres
- Mensageria: Transactional Outbox (polling), Inbox idempotente (INSERT ON CONFLICT), CorrelationId nos headers do Kafka

## Comandos
- Gate completo (o mesmo que o orquestrador roda): `scripts/gate.sh`
- Build: `dotnet build -c Release -warnaserror`
- Testes: `dotnet test -c Release`
- Formatar: `dotnet format`

## Regras inegociáveis
- Nunca rode `git push`, `git merge`, `git rebase` nem `gh ...`: o orquestrador (`scripts/dev-flow.sh`) faz commit, push, PR e merge.
- Nunca altere `.env*`, `.github/workflows/**`, `.claude/**` nem migrations já existentes na `main`.
- Todo comportamento novo tem teste. Nunca remova, desative, ignore (`Skip`) ou afrouxe um teste para fazê-lo passar.
- Não existe ninguém para responder perguntas durante a execução. Em caso de ambiguidade, escolha a opção mais conservadora, registre em "Premissas" e siga.
- Mantenha o escopo do plano. Melhorias fora do plano viram uma nota no resumo final, não código.
- Commits e títulos de PR seguem Conventional Commits: feat, fix, perf, refactor, docs, test, chore, build, ci.
