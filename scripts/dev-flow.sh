#!/usr/bin/env bash
# dev-flow.sh — card → plano → código → gate → validação → PR → auto-merge
#
# Uso:
#   scripts/dev-flow.sh "texto do card"
#   scripts/dev-flow.sh -f card.md
#   CARD_ID=FISC-123 scripts/dev-flow.sh -f card.md
#
# Saída: 0 = PR aberto com auto-merge armado (ou já mergeado)
#        2 = PR aberto, aguardando humano (risco alto, caminho sensível, agentes não convergiram)
#        1 = erro do fluxo
#
# Variáveis úteis (todas opcionais):
#   BASE=main            branch base
#   MAX_ROUNDS=4         ciclos gate/validação antes de desistir
#   AUTO_MERGE=0         padrão: abre o PR e para, aguardando revisão humana (saída 2)
#                        1 = arma o auto-merge (opt-in, depois do gate e do CI)
#   WAIT_MERGE=0         1 = espera o PR ser mergeado (até 30 min); sai com 2 se não mergear
#   SENSITIVE_RE=...     regex de caminhos que exigem humano ("" desliga a trava)
#   CLAUDE_BIN=claude    binário do Claude Code
#   GATE=scripts/gate.sh comando do gate determinístico
#   CODER_STACK_TOOLS="Bash(npm *);Bash(npx *)"  ferramentas Bash da stack para os agentes
#   VALIDATOR_STACK_TOOLS=...  ferramentas de teste/build do validator (padrão: só testes e build da stack)
#                        (padrão: detectado pela raiz, ver scripts/stack.sh; "" = nenhuma)
set -euo pipefail

BASE="${BASE:-main}"
MAX_ROUNDS="${MAX_ROUNDS:-4}"
AUTO_MERGE="${AUTO_MERGE:-0}"
WAIT_MERGE="${WAIT_MERGE:-0}"
CLAUDE_BIN="${CLAUDE_BIN:-claude}"
GATE="${GATE:-scripts/gate.sh}"
# `-` (sem dois-pontos): só usa o padrão se a variável não existir; SENSITIVE_RE="" desliga.
SENSITIVE_RE="${SENSITIVE_RE-(^|/|\.)(Tax|Fiscal|Fin|Auth|Identity)[A-Za-z.]*/|(^|/)Migrations/|^\.github/|Dockerfile|docker-compose}"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/stack.sh
. "$HERE/stack.sh"

log() { printf '\n\033[1;34m[flow]\033[0m %s\n' "$*" >&2; }
die() { printf '\n\033[1;31m[flow] ERRO:\033[0m %s\n' "$*" >&2; exit 1; }
trap 'printf "\n[flow] falhou na linha %s. Artefatos em: %s/.flow\n" "$LINENO" "${WT:-?}" >&2' ERR

# agent <nome> [flags...]  — o prompt chega pelo stdin
# FLOW_AGENT deixa o hook saber qual agente está escrevendo (ex.: só o documenter altera CLAUDE.md).
agent() { local name="$1"; shift; FLOW_AGENT="$name" "$CLAUDE_BIN" -p --agent "$name" "$@"; }
commit_all() { git add -A && { git diff --cached --quiet || git commit -q -m "wip(agent): $1"; }; }

# ---------- entrada ----------
if [ "${1:-}" = "-f" ]; then
  [ -f "${2:-}" ] || die "arquivo do card não encontrado: ${2:-}"
  CARD_TEXT="$(cat "$2")"
else
  CARD_TEXT="${1:-}"
fi
[ -n "${CARD_TEXT//[[:space:]]/}" ] || die 'uso: scripts/dev-flow.sh "texto do card" | -f arquivo.md'
CARD_ID="${CARD_ID:-}"

command -v "$CLAUDE_BIN" >/dev/null || die "claude não encontrado no PATH"
command -v gh >/dev/null || die "gh não encontrado no PATH"
gh auth status >/dev/null 2>&1 || die "gh não autenticado (rode: gh auth login)"

FIRST_LINE="$(printf '%s\n' "$CARD_TEXT" | sed -n '/[^[:space:]]/{p;q;}' | cut -c1-72)"
SLUG="$(printf '%s' "${CARD_ID:+$CARD_ID }$FIRST_LINE" | tr '[:upper:]' '[:lower:]' \
        | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' | cut -c1-40 | sed -E 's/-+$//')"
SLUG="${SLUG:-task}"
RUN_ID="${SLUG}-$(date +%m%d%H%M%S)"
BRANCH="agent/${RUN_ID}"

# ---------- worktree isolado ----------
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
git fetch origin "$BASE" --quiet
WT="$(dirname "$ROOT")/.flow-worktrees/$(basename "$ROOT")/${RUN_ID}"
mkdir -p "$(dirname "$WT")"
# Windows limita caminhos a 260 caracteres sem isto; worktrees e nomes de decisões passam disso fácil.
git config core.longpaths true
EXCL="$(git rev-parse --git-common-dir)/info/exclude"
mkdir -p "$(dirname "$EXCL")"
for ignored in '.flow/' '.flow-input/'; do
  grep -qxF "$ignored" "$EXCL" 2>/dev/null || echo "$ignored" >> "$EXCL"
done
git worktree add --quiet -b "$BRANCH" "$WT" "origin/$BASE"
cd "$WT"
mkdir -p .flow
export FLOW_ACTIVE=1 FLOW_BASE="$BASE"

# ---------- ferramentas dos agentes, pela stack detectada no worktree ----------
# CODER_STACK_TOOLS (separado por ';') substitui a detecção. Vazio = nenhuma ferramenta de stack.
STACK_TOOLS=()
if [ -n "${CODER_STACK_TOOLS+x}" ]; then
  IFS=';' read -r -a STACK_TOOLS <<< "$CODER_STACK_TOOLS" || true
else
  for s in $(detect_stacks .); do
    while IFS= read -r t; do STACK_TOOLS+=("$t"); done < <(stack_tools_for "$s")
  done
fi
# Validator é somente leitura: só testes e build da stack, nunca publicar ou instalar.
# VALIDATOR_STACK_TOOLS substitui essa lista (mesmo formato de CODER_STACK_TOOLS).
CHECK_TOOLS=()
if [ -n "${VALIDATOR_STACK_TOOLS+x}" ]; then
  IFS=';' read -r -a CHECK_TOOLS <<< "$VALIDATOR_STACK_TOOLS" || true
else
  for s in $(detect_stacks .); do
    while IFS= read -r t; do CHECK_TOOLS+=("$t"); done < <(stack_check_tools_for "$s")
  done
fi
CODER_TOOLS=(Read Edit Write Glob Grep ${STACK_TOOLS[@]+"${STACK_TOOLS[@]}"} "Bash(scripts/gate.sh)"
             "Bash(git status *)" "Bash(git diff *)" "Bash(git log *)" "Bash(ls *)")
VALIDATOR_TOOLS=(Read Glob Grep ${CHECK_TOOLS[@]+"${CHECK_TOOLS[@]}"}
                 "Bash(git diff *)" "Bash(git log *)" "Bash(git show *)" "Bash(git status *)")
log "branch $BRANCH · worktree $WT"

# ---------- 1/5 planejamento ----------
log "1/5 planejamento (planner)"
printf '%s\n' "$CARD_TEXT" | agent planner --permission-mode dontAsk --max-turns 40 --allowedTools Read Glob Grep > .flow/plan.md \
  || die "planner falhou"
[ -s .flow/plan.md ] || die "planner não devolveu nada"
if grep -q '^BLOCKED:' .flow/plan.md; then die "planner bloqueado: $(grep -m1 '^BLOCKED:' .flow/plan.md)"; fi
RISK="$(sed -nE 's/^RISK:[[:space:]]*(LOW|HIGH).*/\1/p' .flow/plan.md | tail -n1)"
RISK="${RISK:-HIGH}"
ARCH="$(sed -nE 's/^ARCH:[[:space:]]*(EXISTING|NEW).*/\1/p' .flow/plan.md | tail -n1)"
ARCH="${ARCH:-NEW}"   # sem ARCH no plano, trata como projeto novo (conservador)
if [ "$ARCH" = "NEW" ]; then
  RISK=HIGH
fi
TITLE="$(sed -nE 's/^TITLE:[[:space:]]*//p' .flow/plan.md | head -n1)"
# aceita "HUMANO: x", "- HUMANO: x" e "- `HUMANO: x`"
# shellcheck disable=SC2016  # a crase é literal na regex
HUMAN_ITEM="$(grep -m1 -E '^[[:space:]]*([-*][[:space:]]*)?`?HUMANO:' .flow/plan.md | sed -E 's/^[[:space:]]*([-*][[:space:]]*)?`?//; s/`[[:space:]]*$//' || true)"
# "HUMANO: nenhuma" é o marcador de "sem decisão pendente", não uma decisão
if [[ "${HUMAN_ITEM,,}" =~ ^humano:[[:space:]]*nenhuma[[:space:].]*$ ]]; then HUMAN_ITEM=""; fi
log "arquitetura: $ARCH · risco: $RISK"

# ---------- 2/5 implementação ----------
log "2/5 implementação (coder)"
{ printf 'Implemente o plano abaixo neste repositório. Siga o CLAUDE.md. Ao final rode scripts/gate.sh.\n\n'
  cat .flow/plan.md; } \
  | agent coder --permission-mode acceptEdits --max-turns 80 --allowedTools "${CODER_TOOLS[@]}" > .flow/coder.md \
  || log "aviso: coder terminou com erro (o gate decide)"
commit_all "implementação"

# ---------- 3-4/5 gate determinístico + validação independente ----------
VERDICT="FAIL"; round=0
for round in $(seq 1 "$MAX_ROUNDS"); do
  log "3/5 gate determinístico (rodada $round/$MAX_ROUNDS)"
  if ! "$GATE" > .flow/gate.log 2>&1; then
    if [ "$round" -ge "$MAX_ROUNDS" ]; then log "gate falhou na última rodada"; break; fi
    log "gate falhou → debugger"
    { printf 'O gate falhou. Corrija a causa raiz sem enfraquecer testes. Fim do log:\n\n```\n'
      tail -n 150 .flow/gate.log
      printf '```\n\nPlano de referência:\n\n'
      cat .flow/plan.md; } \
      | agent debugger --permission-mode acceptEdits --max-turns 60 --allowedTools "${CODER_TOOLS[@]}" > ".flow/debug-$round.md" \
      || log "aviso: debugger terminou com erro"
    commit_all "correção do gate (rodada $round)"
    continue
  fi

  log "4/5 validação independente (validator)"
  { printf 'Revise a implementação do plano abaixo. Diff: git diff origin/%s...HEAD. Termine com VERDICT: PASS ou VERDICT: FAIL.\n\n' "$BASE"
    cat .flow/plan.md; } \
    | agent validator --permission-mode dontAsk --max-turns 40 --allowedTools "${VALIDATOR_TOOLS[@]}" > ".flow/review-$round.md" \
    || log "aviso: validator terminou com erro"
  VERDICT="$(sed -nE 's/^VERDICT:[[:space:]]*(PASS|FAIL).*/\1/p' ".flow/review-$round.md" | tail -n1)"
  VERDICT="${VERDICT:-FAIL}"
  [ "$VERDICT" = "PASS" ] && break
  if [ "$round" -ge "$MAX_ROUNDS" ]; then log "validator reprovou na última rodada"; break; fi

  log "validator reprovou → coder corrige os achados"
  { printf 'O revisor independente reprovou. Corrija SOMENTE os achados BLOCKER e MAJOR abaixo. Rode scripts/gate.sh no final.\n\n'
    cat ".flow/review-$round.md"; printf '\n\nPlano de referência:\n\n'; cat .flow/plan.md; } \
    | agent coder --permission-mode acceptEdits --max-turns 60 --allowedTools "${CODER_TOOLS[@]}" > ".flow/fix-$round.md" \
    || log "aviso: coder (correção) terminou com erro"
  commit_all "correções da revisão (rodada $round)"
done

FAILED=0
[ "$VERDICT" = "PASS" ] || FAILED=1

# ---------- 5/5 documentação (README por pasta + docs/decisoes/ + índice no CLAUDE.md) ----------
# Roda mesmo se a entrega falhou: o documenter registra o estado real, não diz que está pronto.
# Slug do arquivo de decisões: do título do planner, sem o tipo, sem acentos e sem cortar palavra.
DOC_SLUG="$(printf '%s' "$TITLE" | sed -E 's/^[^:]*: *//' \
  | sed 's/á/a/g;s/à/a/g;s/â/a/g;s/ã/a/g;s/é/e/g;s/ê/e/g;s/í/i/g;s/ó/o/g;s/ô/o/g;s/õ/o/g;s/ú/u/g;s/ç/c/g' \
  | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' | cut -c1-50 | sed -E 's/-+$//')"
DOC_SLUG="${DOC_SLUG:-entrega}"
log "5/5 documentação (documenter)"
{ printf 'Documente a entrega abaixo. Base: origin/%s. Branch: %s. Slug do arquivo de decisões: %s. Veredito final: %s (rodadas: %s/%s).\n\n' "$BASE" "$BRANCH" "$DOC_SLUG" "$VERDICT" "$round" "$MAX_ROUNDS"
  cat .flow/plan.md; } \
  | agent documenter --permission-mode acceptEdits --max-turns 40 --allowedTools Read Glob Grep Write Edit "Bash(git diff *)" "Bash(git log *)" "Bash(ls *)" > .flow/docs.md \
  || log "aviso: documenter terminou com erro (o PR segue sem documentação nova)"
commit_all "documentação da entrega"

# ---------- 5/5 PR ----------
log "5/5 pull request"
TITLE_FIXED=0
if ! grep -Eq '^(feat|fix|perf|refactor|docs|test|chore|build|ci)(\([a-z0-9._/-]+\))?!?: .{3,}' <<< "$TITLE"; then
  TITLE="chore: ${FIRST_LINE}"; TITLE_FIXED=1
fi

{ grep -vE '^(ARCH|TITLE|RISK|BLOCKED):' .flow/plan.md
  printf '\n---\n\n### Revisão independente (última rodada)\n\n'
  if [ -f ".flow/review-$round.md" ]; then cat ".flow/review-$round.md"; else printf '_O gate não chegou a passar; sem revisão._\n'; fi
  printf '\n\nRisco (planner): **%s** · Veredito: **%s** · Rodadas: %s/%s\n' "$RISK" "$VERDICT" "$round" "$MAX_ROUNDS"
  if [ -n "$CARD_ID" ]; then printf 'Card: %s\n' "$CARD_ID"; fi
  printf '\n_Gerado por scripts/dev-flow.sh_\n'; } > .flow/pr-body.md

git push -u origin HEAD --quiet
gh label create needs-human  --color D93F0B --description "Requer revisão humana antes do merge" --force >/dev/null 2>&1 || true
gh label create agent-failed --color B60205 --description "Agentes não convergiram"             --force >/dev/null 2>&1 || true

CREATE_ARGS=(--base "$BASE" --head "$BRANCH" --title "$TITLE" --body-file .flow/pr-body.md)
if [ "$FAILED" = 1 ]; then CREATE_ARGS+=(--draft); fi
PR_URL="$(gh pr create "${CREATE_ARGS[@]}")"
log "PR: $PR_URL"

# ---------- decisão de merge (script decide, não o modelo) ----------
HUMAN_REASON=""
if [ "$FAILED" = 1 ]; then HUMAN_REASON="os agentes não convergiram (veredito $VERDICT após $round rodadas)"; fi
if [ -z "$HUMAN_REASON" ] && [ -n "$HUMAN_ITEM" ]; then HUMAN_REASON="decisão humana pendente: $(printf '%s' "$HUMAN_ITEM" | cut -c1-200)"; fi
if [ -z "$HUMAN_REASON" ] && [ "$ARCH" = "NEW" ]; then HUMAN_REASON="projeto novo: a arquitetura proposta precisa de aprovação humana"; fi
if [ -z "$HUMAN_REASON" ] && [ "$RISK" != "LOW" ]; then HUMAN_REASON="o planner classificou o risco como $RISK"; fi
if [ -z "$HUMAN_REASON" ] && [ "$TITLE_FIXED" = 1 ]; then HUMAN_REASON="o título não seguia Conventional Commits e foi ajustado"; fi
if [ -z "$HUMAN_REASON" ] && [ -n "$SENSITIVE_RE" ]; then
  HIT="$(git diff --name-only "origin/$BASE...HEAD" | grep -E "$SENSITIVE_RE" | head -n 3 | tr '\n' ' ' || true)"
  if [ -n "$HIT" ]; then HUMAN_REASON="toca caminho sensível: $HIT"; fi
fi

if [ -n "$HUMAN_REASON" ]; then
  gh pr edit "$PR_URL" --add-label needs-human >/dev/null
  if [ "$FAILED" = 1 ]; then gh pr edit "$PR_URL" --add-label agent-failed >/dev/null; fi
  gh pr comment "$PR_URL" --body "Auto-merge não armado: ${HUMAN_REASON}. Revise e faça o merge manualmente." >/dev/null
  log "PR aguardando humano: $HUMAN_REASON"
  exit 2
fi

if [ "$AUTO_MERGE" = "1" ]; then
  if gh pr merge "$PR_URL" --auto --squash --delete-branch; then
    log "auto-merge armado: o GitHub faz o merge quando os checks obrigatórios passarem"
  else
    log "auto-merge indisponível no repositório; aguardando os checks"
    gh pr checks "$PR_URL" --watch
    gh pr merge "$PR_URL" --squash --delete-branch
  fi
else
  log "PR aguardando revisão humana. Faça o merge depois de revisar: $PR_URL"
  exit 2
fi

if [ "$WAIT_MERGE" = "1" ] && [ "$AUTO_MERGE" = "1" ]; then
  MERGED=0
  for _ in $(seq 1 120); do
    STATE="$(gh pr view "$PR_URL" --json state -q .state)"
    if [ "$STATE" = "MERGED" ]; then MERGED=1; break; fi
    [ "$STATE" = "CLOSED" ] && die "PR fechado sem merge: $PR_URL"
    sleep 15
  done
  if [ "$MERGED" != "1" ]; then
    log "PR ainda não mergeado após 30 min: $PR_URL (confira o check ci). Saindo com 2."
    exit 2
  fi
  log "PR mergeado. A release (release-please) e o deploy seguem pelo GitHub Actions."
elif [ "$WAIT_MERGE" = "1" ]; then
  log "WAIT_MERGE ignorado: exige AUTO_MERGE=1"
fi

log "pronto: $PR_URL (artefatos em $WT/.flow)"
