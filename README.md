# dev-skills-kit

Kit completo para um fluxo de desenvolvimento .NET em que um card vira Pull Request, passa por CI, é mesclado e vai para produção. Contém as skills, os agentes que as usam, os hooks que bloqueiam ações perigosas, o orquestrador e os workflows do GitHub.

## Estrutura do repositório

```
card-planning/ debug-build-failure/ dotnet-cqrs-conventions/
ef-migration-safety/ ship-pr/        skills (cada pasta tem um SKILL.md)
CLAUDE.md                            regras lidas por todos os agentes
.claude/
  agents/    planner · coder · validator · debugger · releaser
  hooks/     protect-files.sh · guard-bash.sh
  settings.json                      registra os hooks e nega push, merge e release aos agentes
scripts/
  dev-flow.sh                        orquestrador: card → PR
  gate.sh                            build, format e testes, sem LLM
  setup-repo.sh                      configura o GitHub (uma vez)
  remote/deploy.sh                   roda no servidor: pull, up, health check, rollback
.github/workflows/
  ci.yml                             check obrigatório "ci" (título, format, build, testes)
  release.yml                        release-please e deploy
release-please-config.json · .release-please-manifest.json
```

As skills ficam na raiz para facilitar a leitura. Na instalação elas vão para `.claude/skills/` do projeto, onde os agentes as encontram pelo nome.

## Fluxograma completo

```mermaid
flowchart TD
    U[/"/ship-pr 'texto do card'"/] --> S[skill ship-pr chama scripts/dev-flow.sh]
    S --> W["Worktree isolado, branch agent/RUN_ID<br/>FLOW_ACTIVE=1 (hooks protegem arquivos)"]
    W --> P["1 · PLANNER (opus, somente leitura)<br/>skills: card-planning, ef-migration-safety"]
    P --> PB{"Saída contém BLOCKED?"}
    PB -- sim --> XF([Erro: fluxo para])
    PB -- não --> C0["2 · CODER (sonnet), TDD<br/>skills: dotnet-cqrs-conventions, ef-migration-safety"]
    C0 --> CM0["commit wip(agent)"]
    CM0 --> G{"3 · GATE: scripts/gate.sh<br/>restore, format, build -warnaserror, test"}
    G -- falhou e há rodadas --> D["DEBUGGER (sonnet)<br/>skill: debug-build-failure"]
    D --> CM1["commit de correção"] --> G
    G -- falhou na última rodada --> FIM
    G -- passou --> V{"4 · VALIDATOR (opus, somente leitura)<br/>VERDICT: PASS ou FAIL"}
    V -- FAIL e há rodadas --> CF["CODER corrige só BLOCKER e MAJOR"]
    CF --> CM2["commit"] --> G
    V -- PASS --> FIM
    V -- FAIL na última rodada --> FIM
    FIM["5 · PR: título Conventional Commits (senão vira chore:)<br/>git push e gh pr create"] --> DR{"Motivos para humano?<br/>FAIL, risco não LOW, título ajustado,<br/>caminho sensível (Tax, Auth, Migrations, .github, Dockerfile)"}
    DR -- sim --> NH["label needs-human (+ agent-failed se FAIL)<br/>comentário no PR, saída 2"]
    DR -- não --> AM{"AUTO_MERGE=1?"}
    AM -- sim --> ARM["gh pr merge --auto --squash<br/>saída 0"]
    AM -- não --> OPEN["PR aberto, nada mais"]
    ARM --> CI
    OPEN --> CI
    NH --> CI

    CI{"CI no GitHub (check 'ci')<br/>título, dotnet format --verify, build, testes"}
    CI -- falhou --> RJ["PR fica bloqueado.<br/>Releaser só lê logs de falha de deploy"]
    CI -- passou --> MG["Merge squash na main"]
    MG --> RP["release.yml: release-please<br/>cria ou atualiza o PR de release"]
    RP --> AR{"AUTO_RELEASE=true?"}
    AR -- sim --> ARR["Auto-merge do PR de release"]
    AR -- não --> HM["Você mergeia o PR de release<br/>(botão de produção)"]
    ARR --> REL["Release criada: tag vX.Y.Z"]
    HM --> REL
    REL --> DEP["Job deploy (environment production)<br/>build e push da imagem ghcr.io"]
    DEP --> SSH["SSH: deploy.sh vX.Y.Z<br/>docker compose pull e up, health check"]
    SSH -- saudável --> OK([Versão no ar])
    SSH -- falhou --> RB["Rollback automático para a tag anterior"]
    RB --> RLS["Releaser diagnostica o log<br/>(não faz deploy nem rollback)"]
```

## Quem faz o quê

| Etapa | Quem executa | Onde |
| --- | --- | --- |
| Planejar, codar, validar, corrigir | agentes planner, coder, validator, debugger | sua máquina, no worktree do `dev-flow.sh` |
| Gate de build e testes | `scripts/gate.sh` (sem LLM) | sua máquina e em cada rodada |
| Check obrigatório `ci` | `.github/workflows/ci.yml` | GitHub Actions |
| Auto-merge | GitHub, depois que `ci` passa | GitHub |
| PR de release e tag | release-please (`release.yml`) | GitHub Actions |
| Build da imagem e deploy | job `deploy` + `scripts/remote/deploy.sh` | GitHub Actions e servidor |
| Diagnóstico de falha de deploy | agente releaser | sua máquina, sob demanda |

## Pré-requisitos

- Git Bash ou WSL (o orquestrador e os hooks são shell), `jq`, `gh` autenticado e `claude` logado.
- SDK do .NET 10.
- No GitHub: permissão de admin para rodar `setup-repo.sh`.

## Instalação

**1. Copie o kit para o repositório-alvo** (faça commit na `main` antes de rodar o fluxo, porque o worktree nasce de `origin/main`):

```powershell
git clone https://github.com/josuecorrea/dev-skills-kit.git
```

```powershell
Copy-Item -Recurse dev-skills-kit\CLAUDE.md, dev-skills-kit\.claude, dev-skills-kit\scripts, dev-skills-kit\.github, dev-skills-kit\release-please-config.json, dev-skills-kit\.release-please-manifest.json -Destination "SEU-REPO\" -Force
```

**2. Coloque as skills onde os agentes as procuram:**

```powershell
Copy-Item -Recurse dev-skills-kit\card-planning, dev-skills-kit\debug-build-failure, dev-skills-kit\dotnet-cqrs-conventions, dev-skills-kit\ef-migration-safety, dev-skills-kit\ship-pr -Destination "SEU-REPO\.claude\skills\" -Force
```

**3. Ajuste ao seu código:**
- preencha as seções `PREENCHER` em `.claude/skills/dotnet-cqrs-conventions/SKILL.md`;
- ajuste `SENSITIVE_RE` no topo de `scripts/dev-flow.sh` aos nomes das suas pastas;
- ajuste `scripts/gate.sh` (caminho do `.sln`, front-end, se houver);
- ajuste `scripts/remote/deploy.sh` e o `docker-compose.yml` do servidor para usar `${APP_TAG}`.

**4. Configure o GitHub (uma vez):**

```powershell
scripts/setup-repo.sh
```

Depois, crie os secrets e variáveis que o script indica: `RELEASE_PLEASE_TOKEN`, `DEPLOY_SSH_KEY`, variável `DEPLOY_HOST` e o environment `production`. Sem o `RELEASE_PLEASE_TOKEN`, o PR de release não dispara o CI e fica preso.

**5. Marque `AUTO_RELEASE` só depois do primeiro teste:**

```powershell
gh variable set AUTO_RELEASE --body true
```

## Como usar

Teste primeiro sem auto-merge, com um card pequeno:

```powershell
$env:AUTO_MERGE = "0"
```

```powershell
/ship-pr "Corrigir typo na mensagem de erro de login"
```

Para diagnosticar falha de deploy, peça ao Claude para usar o agente releaser com o log do workflow.

## Status

Experimental. O fluxo não foi validado de ponta a ponta com o Claude Code, o `gh` e o GitHub Actions reais. Comece com `AUTO_MERGE=0` e confira cada PR antes de liberar o auto-merge.
