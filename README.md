# dev-skills-kit

Kit para um fluxo em que um card vira Pull Request, passa por CI, é mesclado e, se configurado, vai para produção. O kit **não impõe arquitetura**: num projeto existente os agentes seguem os padrões do código; num projeto novo eles propõem uma arquitetura compatível com o problema, e um humano aprova antes do merge.

## Estrutura do repositório

```
architecture-context/            descobre se o projeto é EXISTING ou NEW e qual arquitetura usar
existing-code-conventions/       segue os padrões do código existente (não impõe nenhum)
card-planning/                   transforma o card em plano com critérios de aceite e risco
debug-build-failure/             diagnostica falha do gate a partir do log
ef-migration-safety/             regras de migrations (quando o projeto tem banco com migrations)
auth-and-secrets/                rotas que exigem autenticação, mecanismo e segredos em variável de ambiente
db-schema-design/                nomes, tipos, chaves e índices, conforme o tipo da aplicação
observability/                   logs JSON, métricas Prometheus (RED), traces OpenTelemetry e exportação para Datadog, Grafana, Elastic
ship-pr/                         comando /ship-pr que dispara o orquestrador
CLAUDE.md                        stack e regras lidas por todos os agentes (preencher)
.claude/
  agents/    planner · coder · validator · debugger · documenter · releaser
  hooks/     protect-files.sh · guard-bash.sh
  settings.json
scripts/
  dev-flow.sh                    orquestrador: card → PR
  gate.sh                        build, formatação e testes, por stack detectada
  stack.sh                       detecta a stack pela raiz (.NET, Maven, Gradle, Go, Rust, Python)
  setup-repo.sh                  configura o GitHub (uma vez)
  remote/deploy.sh               roda no servidor: pull, up, health check, rollback
.github/workflows/
  ci.yml                         check obrigatório "ci" (título sempre; passos .NET quando há projeto)
  release.yml                    release-please e deploy
release-please-config.json · .release-please-manifest.json
```

As skills ficam na raiz para facilitar a leitura. Na instalação, cada pasta vai para `.claude/skills/` do projeto.

## Como a arquitetura é decidida

| Situação | O que o planner faz | Resultado |
| --- | --- | --- |
| Projeto com código (`EXISTING`) | Lê o repositório, extrai os padrões, cita exemplos `arquivo:linha` | A feature segue esses padrões. Desvio exige justificativa e risco HIGH |
| Projeto sem código (`NEW`) | Parte dos requisitos e propõe a arquitetura mais simples que os atende | Risco HIGH e `needs-human`: um humano aprova a arquitetura antes do merge |

CQRS, Event Sourcing e mensageria não são padrão do kit. Só entram com justificativa explícita no plano.

## Fluxograma completo

```mermaid
flowchart TD
    U[/"/ship-pr 'texto do card'"/] --> S[ship-pr grava o card e chama dev-flow.sh -f]
    S --> W["Worktree isolado, branch agent/RUN_ID"]
    W --> AC["0 · ARCHITECTURE-CONTEXT<br/>projeto EXISTING ou NEW?"]
    AC --> P["1 · PLANNER (opus, somente leitura)<br/>skills: card-planning, ef-migration-safety"]
    P --> PB{"Saída contém BLOCKED?"}
    PB -- sim --> XF([Erro: fluxo para])
    PB -- não --> C["2 · CODER (sonnet), TDD<br/>skills: existing-code-conventions, ef-migration-safety"]
    C --> G{"3 · GATE: scripts/gate.sh<br/>detecta a stack pela raiz; falha se não reconhecer nenhuma"}
    G -- falhou e há rodadas --> D["DEBUGGER (sonnet)<br/>skill: debug-build-failure"] --> G
    G -- falhou na última rodada --> FIM
    G -- passou --> V{"4 · VALIDATOR (opus, somente leitura)<br/>consistência com o padrão, corretude, isolamento, testes"}
    V -- FAIL e há rodadas --> CF["CODER corrige só BLOCKER e MAJOR"] --> G
    V -- PASS --> FIM
    V -- FAIL na última rodada --> FIM
    FIM["5 · PR: título Conventional Commits<br/>git push e gh pr create"] --> DR{"Motivo para humano?<br/>ARCH NEW, FAIL, risco não LOW,<br/>título ajustado, caminho sensível"}
    DR -- sim --> NH(["PR com needs-human<br/>saída 2"])
    DR -- não --> AM{"AUTO_MERGE=1? (padrão: 0)"}
    AM -- sim --> ARM(["gh pr merge --auto --squash<br/>saída 0"])
    AM -- não --> OPEN(["PR aberto, aguardando revisão humana<br/>saída 2"])
    ARM --> CI
    OPEN --> CI
    NH --> CI

    CI{"CI no GitHub (check 'ci')<br/>título sempre; .NET quando há projeto"}
    CI -- falhou --> RJ(["PR bloqueado: corrige-se e roda-se de novo"])
    CI -- passou --> MG["Merge squash na main"]
    MG --> RP["release.yml: release-please<br/>cria ou atualiza o PR de release"]
    RP --> AR{"AUTO_RELEASE=true?"}
    AR -- sim --> ARR["Auto-merge do PR de release"]
    AR -- não --> HM["Você mergeia o PR de release<br/>(botão de produção)"]
    ARR --> REL["Release: tag vX.Y.Z"]
    HM --> REL
    REL --> DEP["Job deploy (environment production)<br/>build e push da imagem"]
    DEP --> SSH["SSH: deploy.sh vX.Y.Z, health check"]
    SSH -- saudável --> OK([Versão no ar])
    SSH -- falhou --> RB["Rollback automático para a tag anterior"]
    RB --> RLS["Releaser diagnostica o log<br/>(não faz deploy nem rollback)"]
```

## Quem faz o quê

| Etapa | Quem executa | Onde |
| --- | --- | --- |
| Classificar arquitetura e planejar | architecture-context, planner | sua máquina, no worktree |
| Codar, validar, corrigir | coder, validator, debugger | sua máquina, no worktree |
| Documentar a entrega (README por pasta, `docs/decisoes/` e índice no CLAUDE.md) | documenter | sua máquina, no worktree, antes do PR |
| Gate de build e testes | `scripts/gate.sh` (sem LLM) | sua máquina e em cada rodada |
| Check obrigatório `ci` | `.github/workflows/ci.yml` | GitHub Actions |
| Auto-merge | GitHub, depois que `ci` passa | GitHub |
| PR de release e tag | release-please (`release.yml`) | GitHub Actions |
| Build da imagem e deploy | job `deploy` + `scripts/remote/deploy.sh` | GitHub Actions e servidor |
| Diagnóstico de falha de deploy | agente releaser | sua máquina, sob demanda |

## Pré-requisitos

- Git Bash ou WSL (o orquestrador e os hooks são shell), `jq`, `gh` autenticado e `claude` logado.
- A stack do seu projeto instalada: .NET (SDK 10), JDK 21 com Maven ou Gradle, Go, Rust (`cargo`) ou Python (com `ruff` e `pytest`).
- No GitHub: permissão de admin para rodar `setup-repo.sh`.

## Instalação

**1. Copie o kit para o repositório-alvo.** Faça commit na `main` antes de rodar o fluxo, porque o worktree nasce de `origin/main`.

```powershell
git clone https://github.com/josuecorrea/dev-skills-kit.git
```

```powershell
Copy-Item -Recurse dev-skills-kit\CLAUDE.md, dev-skills-kit\.claude, dev-skills-kit\scripts, dev-skills-kit\.github, dev-skills-kit\release-please-config.json, dev-skills-kit\.release-please-manifest.json -Destination "SEU-REPO\" -Force
```

**2. Coloque as skills onde os agentes as procuram:**

```powershell
Copy-Item -Recurse dev-skills-kit\architecture-context, dev-skills-kit\existing-code-conventions, dev-skills-kit\card-planning, dev-skills-kit\debug-build-failure, dev-skills-kit\ef-migration-safety, dev-skills-kit\auth-and-secrets, dev-skills-kit\db-schema-design, dev-skills-kit\observability, dev-skills-kit\ship-pr -Destination "SEU-REPO\.claude\skills\" -Force
```

**3. Ajuste ao seu projeto:**
- preencha a stack em `CLAUDE.md` (a seção `PREENCHER`);
- o gate detecta a stack pela raiz do projeto (`scripts/stack.sh`): .NET (`.sln`/`.csproj`), Maven (`pom.xml`), Gradle (`build.gradle`), Go (`go.mod`), Rust (`Cargo.toml`) ou Python (`pyproject.toml`, `requirements.txt`, `setup.py`). Ele falha de propósito se não reconhecer nenhuma. Para outra stack, ou monorepo, adicione um ramo em `stack.sh` e `gate.sh`, ou ajuste `GATE` no `dev-flow.sh`. O Python usa `ruff` e `pytest`, que precisam estar instalados;
- ajuste `SENSITIVE_RE` no topo de `scripts/dev-flow.sh` aos caminhos de domínio sensível do seu projeto (ex.: fiscal, autenticação, migrations);
- se o servidor de deploy for usado, ajuste `scripts/remote/deploy.sh` e o `docker-compose.yml` para usar `${APP_TAG}`.

**4. Configure o GitHub (uma vez):**

```powershell
scripts/setup-repo.sh
```

Depois, crie os secrets e variáveis que o script indica: `RELEASE_PLEASE_TOKEN`, `DEPLOY_SSH_KEY`, variável `DEPLOY_HOST` e o environment `production`. Sem o `RELEASE_PLEASE_TOKEN`, o PR de release não dispara o CI.

**5. Marque `AUTO_RELEASE` só depois do primeiro teste:**

```powershell
gh variable set AUTO_RELEASE --body true
```

## Como usar

Teste primeiro sem auto-merge, com um card pequeno, em um projeto que já existe:

```powershell
$env:AUTO_MERGE = "0"
```

```powershell
/ship-pr "Corrigir typo na mensagem de erro de login"
```

Para diagnosticar falha de deploy, peça ao Claude para usar o agente releaser com o log do workflow.

## Status

Experimental. O fluxo foi validado de ponta a ponta com o Claude Code real só no repositório de teste `dev-skills-kit-test`, sem auto-merge. O padrão é `AUTO_MERGE=0`: o PR fica aberto e o merge é feito por uma pessoa, depois da revisão. Só ligue `AUTO_MERGE=1` conscientemente.
