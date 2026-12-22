---
name: dotnet-cqrs-conventions
description: Convenções de código do projeto em .NET (CQRS com MediatR, EF Core, multi-tenant, mensageria Kafka com outbox/inbox, testes). Use ao escrever ou revisar código C# do backend.
user-invocable: false
---

# Convenções do backend

> **Preencha as seções marcadas com PREENCHER.** Esta skill só rende o que você colocar de convenção real do seu código. Quanto mais específica, menos o agente inventa.

## Estrutura (PREENCHER)
- Onde ficam commands, queries, handlers, validators, entidades, DTOs: `...`
- Nome de handlers e de testes: `...`
- Como erros de domínio são retornados (exceção, Result, ProblemDetails): `...`

## CQRS / MediatR
- Command altera estado e não devolve dados de leitura; Query não altera estado.
- Um handler por request. Lógica de domínio na entidade/serviço de domínio, não no controller.
- Validação na borda (pipeline behavior ou validator), nunca só no front.

## Multi-tenant (as duas camadas, sempre)
- Toda entidade de tenant tem `TenantId` e entra no **Global Query Filter** do EF Core.
- Toda tabela de tenant tem **RLS** no Postgres. Tabela nova sem política de RLS é BLOCKER.
- `IgnoreQueryFilters()` só com justificativa em comentário e teste.

## Mensageria
- Publicação via **Transactional Outbox** na mesma transação do estado. Nunca publicar direto no Kafka dentro do handler.
- Consumo idempotente via **Inbox** (`INSERT ... ON CONFLICT`). Handler que não suporta reentrega é BLOCKER.
- Propague `CorrelationId` pelos headers em toda mensagem.

## Testes
- Unitário para regra de domínio; integração com banco real (Testcontainers) para consultas, RLS e outbox.
- Nome descreve o comportamento. Um cenário por teste. Sem `Skip`, sem `Thread.Sleep`.
- Proibido assert que só repete o mock.

## Estilo
- `dotnet format` define o estilo. Warnings são erros (`-warnaserror`).
