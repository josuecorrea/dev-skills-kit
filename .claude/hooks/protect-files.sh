#!/usr/bin/env bash
# PreToolUse (Edit|Write): bloqueia edição de arquivos protegidos.
# Saída 2 = bloqueia e devolve a mensagem ao agente.
#  - Sempre protegido: .env, .git, chaves e certificados.
#  - Protegido só durante o fluxo automático (FLOW_ACTIVE=1, exportado por dev-flow.sh):
#    workflows, configuração dos agentes, scripts do fluxo e migrations que já existem na base.
set -u

INPUT="$(cat)"
# Sem jq não dá para ler o caminho: falha fechada, em vez de deixar tudo passar em silêncio.
if ! command -v jq >/dev/null 2>&1; then
  echo "Bloqueado (protect-files): jq não encontrado; instale jq para editar arquivos com a proteção ativa" >&2
  exit 2
fi
FILE_PATH="$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // empty')"
[ -z "$FILE_PATH" ] && exit 0

FILE_PATH="${FILE_PATH//\\//}"
PROJECT="${CLAUDE_PROJECT_DIR:-$PWD}"
REL="${FILE_PATH#"$PROJECT"/}"

block() { echo "Bloqueado (protect-files): $1 [$REL]" >&2; exit 2; }

case "$REL" in
  .env|.env.*|*/.env|*/.env.*)            block "arquivos .env são protegidos" ;;
  .git/*|*/.git/*)                        block ".git é protegido" ;;
  *.pfx|*.pem|*.key|*.p12)                block "chave ou certificado" ;;
  *appsettings.Production*.json)          block "configuração de produção" ;;
esac

if [ "${FLOW_ACTIVE:-}" = "1" ]; then
  case "$REL" in
    .github/*)                            block "CI/CD só muda por PR humano" ;;
    .claude/*)                            block "a configuração dos agentes é protegida" ;;
    CLAUDE.md)
      # só o documenter atualiza o CLAUDE.md (mapa e índice de decisões); os demais agentes não
      [ "${FLOW_AGENT:-}" = documenter ] || block "CLAUDE.md só é atualizado pelo documenter" ;;
    scripts/dev-flow.sh|scripts/gate.sh|scripts/setup-repo.sh|scripts/remote/*)
                                          block "scripts do fluxo são protegidos" ;;
    *Migrations/*ModelSnapshot.cs)        ;;  # o snapshot muda a cada migration nova (EF Core)
    *Migrations/*.cs|migrations/*|*/migrations/*|db/migrate/*|*/db/migrate/*|db/migration/*|*/db/migration/*|db/changelog/*|*/db/changelog/*)
      # migrations de qualquer stack: EF Core, Alembic, Django, Rails, Flyway, Liquibase, golang-migrate, sqlx
      if git -C "$PROJECT" cat-file -e "origin/${FLOW_BASE:-main}:$REL" 2>/dev/null; then
        block "migration já existe na base: crie uma nova em vez de editar"
      fi ;;
  esac
fi

exit 0
