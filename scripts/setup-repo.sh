#!/usr/bin/env bash
# Configura o repositório para o fluxo automático. Rode UMA vez, com um token de admin do repo.
# Uso: scripts/setup-repo.sh [owner/repo] [branch]
#
# O que faz:
#  1. habilita auto-merge e squash-merge (só squash), apaga a branch ao mergear;
#  2. protege a branch base: PR obrigatório e check "ci" obrigatório (sem exigir aprovação humana);
#  3. cria os labels usados pelo orquestrador.
# Confira cada flag com `gh repo edit --help` na sua versão do gh.
set -euo pipefail

REPO="${1:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}"
BRANCH="${2:-main}"

echo ">> $REPO ($BRANCH)"

gh repo edit "$REPO" \
  --enable-auto-merge \
  --delete-branch-on-merge \
  --enable-squash-merge \
  --enable-merge-commit=false \
  --enable-rebase-merge=false

gh api -X PUT "repos/$REPO/branches/$BRANCH/protection" --input - <<'JSON'
{
  "required_status_checks": { "strict": false, "contexts": ["ci"] },
  "enforce_admins": false,
  "required_pull_request_reviews": null,
  "restrictions": null,
  "required_linear_history": true,
  "allow_force_pushes": false,
  "allow_deletions": false
}
JSON

gh label create needs-human  --repo "$REPO" --color D93F0B --description "Requer revisão humana antes do merge" --force
gh label create agent-failed --repo "$REPO" --color B60205 --description "Agentes não convergiram"             --force

cat <<'MSG'

Pronto. Falta, manualmente:
  - secret RELEASE_PLEASE_TOKEN (PAT ou GitHub App com contents + pull-requests: write):
      sem ele, o PR de release criado pelo workflow não dispara o CI e fica preso;
  - secrets/variáveis do deploy (DEPLOY_SSH_KEY, DEPLOY_HOST) e o environment "production";
  - variável AUTO_RELEASE=true (gh variable set AUTO_RELEASE --body true) para o PR de release
    ser mergeado sozinho. Com false/ausente, o PR de release espera você: é o seu "botão de produção".
MSG
