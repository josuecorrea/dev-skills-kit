# dev-skills-kit

Cinco skills do Claude Code para um fluxo de desenvolvimento .NET em que um card vira um Pull Request. Cada skill fica numa pasta na raiz do repositório, com o `SKILL.md` que o Claude Code lê.

## Skills

| Skill | Como é usada | O que faz |
| --- | --- | --- |
| `card-planning` | Chamada pelo planner ou por você (`/card-planning`) | Transforma um card em plano com critérios de aceite, plano de testes e risco LOW/HIGH. |
| `debug-build-failure` | Chamada pelo debugger ou por você (`/debug-build-failure`) | Diagnostica falha de build, teste ou formatação a partir do log do gate. |
| `dotnet-cqrs-conventions` | Automática, pelos agentes de código | Convenções de CQRS/MediatR, multi-tenant, Outbox/Inbox e testes. **Preencha as seções `PREENCHER` antes de usar.** |
| `ef-migration-safety` | Automática, pelos agentes de planejamento e revisão | Regras de migration em PostgreSQL: expand/contract, RLS, índices concorrentes. |
| `ship-pr` | Só você, com `/ship-pr` | Executa `scripts/dev-flow.sh` com o card e reporta o PR. |

## Fluxo de execução

```mermaid
flowchart TD
    U[/"/ship-pr 'texto do card'"/] --> S[ship-pr chama scripts/dev-flow.sh]
    S --> W["Worktree isolado, branch agent/RUN_ID"]
    W --> P["1 · Planner: card-planning, ef-migration-safety"]
    P --> PB{"BLOCKED?"}
    PB -- sim --> X([Erro: fluxo para])
    PB -- não --> C["2 · Coder: dotnet-cqrs-conventions, ef-migration-safety"]
    C --> G{"3 · Gate: scripts/gate.sh"}
    G -- falhou e há rodadas --> D["Debugger: debug-build-failure"] --> G
    G -- falhou na última rodada --> F
    G -- passou --> V{"4 · Validator: VERDICT"}
    V -- FAIL e há rodadas --> CF["Coder corrige BLOCKER/MAJOR"] --> G
    V -- PASS --> F
    V -- FAIL na última rodada --> F
    F["5 · Pull request"] --> H{"Motivo para humano?<br/>FAIL, risco não LOW, título ajustado, caminho sensível"}
    H -- sim --> NH(["PR com needs-human"])
    H -- não --> AM(["Auto-merge armado"])
```

## Pré-requisitos

- `scripts/dev-flow.sh`, `scripts/gate.sh`, os agentes em `.claude/agents/`, os hooks em `.claude/hooks/` e o `CLAUDE.md` do kit completo. A `ship-pr` não funciona sem eles.
- Git Bash ou WSL (o orquestrador é shell), `jq`, `gh` autenticado e `claude` logado.
- SDK do .NET, porque o gate chama `dotnet`.

## Instalação

**1. Skills no escopo de um projeto** (recomendado para time): copie as pastas para `.claude/skills/` do repositório-alvo.

```powershell
git clone https://github.com/josuecorrea/dev-skills-kit.git
```

```powershell
Copy-Item -Recurse dev-skills-kit\card-planning, dev-skills-kit\debug-build-failure, dev-skills-kit\dotnet-cqrs-conventions, dev-skills-kit\ef-migration-safety, dev-skills-kit\ship-pr -Destination "SEU-REPO\.claude\skills\"
```

**2. Skills no escopo do usuário** (disponíveis em todos os projetos): copie para `~/.claude/skills/`. Evite isso para a `ship-pr`, que só faz sentido onde existe o `dev-flow.sh`.

```powershell
Copy-Item -Recurse dev-skills-kit\card-planning, dev-skills-kit\debug-build-failure, dev-skills-kit\dotnet-cqrs-conventions, dev-skills-kit\ef-migration-safety -Destination "$HOME\.claude\skills\"
```

**3. Depois de instalar:** preencha `PREENCHER` em `dotnet-cqrs-conventions/SKILL.md`, ajuste `SENSITIVE_RE` em `scripts/dev-flow.sh` e rode `scripts/setup-repo.sh` uma vez.

## Teste inicial

Comece sem auto-merge, com um card pequeno:

```powershell
$env:AUTO_MERGE = "0"
```

```powershell
/ship-pr "Corrigir typo na mensagem de erro de login"
```

O README do kit completo avisa que o fluxo ainda não foi validado de ponta a ponta com o Claude Code, o `gh` e o GitHub Actions reais.
