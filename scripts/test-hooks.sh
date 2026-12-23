#!/usr/bin/env bash
# Testes dos hooks de proteção (.claude/hooks). Depende só de bash, jq e git.
# Uso: scripts/test-hooks.sh   (sai com 1 se algum caso falhar)
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOKS="$ROOT/.claude/hooks"
PASSES=0
FAILS=0

# expect <código esperado> <descrição> <comando...>
expect() {
  local want="$1" desc="$2"
  shift 2
  "$@" >/dev/null 2>&1
  local got=$?
  if [ "$got" = "$want" ]; then
    PASSES=$((PASSES + 1))
  else
    echo "FALHA: $desc (esperado $want, veio $got)"
    FAILS=$((FAILS + 1))
  fi
}

# Entrada JSON do PreToolUse para o hook de Bash.
bash_input() { jq -cn --arg c "$1" '{tool_input:{command:$c}}'; }
# Entrada JSON do PreToolUse para o hook de arquivos.
file_input() { jq -cn --arg p "$1" '{tool_input:{file_path:$p}}'; }

guard() { bash_input "$1" | bash "$HOOKS/guard-bash.sh"; }

# --- guard-bash: comandos que o agente nunca roda ---
BLOCKED_CMDS=(
  "dotnet ef database update"
  "alembic upgrade head"
  "alembic downgrade -1"
  "python manage.py migrate"
  "rake db:rollback"
  "bundle exec rake db:migrate"
  "flyway migrate"
  "flyway clean"
  "liquibase update"
  "migrate -path db -database x up"
  "sqlx migrate run"
)
ALLOWED_CMDS=(
  "pytest -q"
  "ruff check ."
  "alembic revision -m criar_pedidos"
  "python manage.py makemigrations"
  "go test ./..."
  "flyway info"
  "git status"
)
for c in "${BLOCKED_CMDS[@]}"; do
  expect 2 "bloqueia: $c" guard "$c"
done
for c in "${ALLOWED_CMDS[@]}"; do
  expect 0 "libera: $c" guard "$c"
done

# --- protect-files: migrations já existentes na base ---
# Repo temporário com origin/main contendo migrations de várias stacks.
TMP="$(mktemp -d)"
# o hook recebe o caminho na forma C:/..., então o projeto temporário usa a mesma forma
if command -v cygpath >/dev/null 2>&1; then TMP="$(cygpath -m "$TMP")"; fi
trap 'rm -rf "$TMP"' EXIT
(
  cd "$TMP" || exit 1
  git init -q -b main
  git config user.email t@t
  git config user.name t
  mkdir -p sql/migrations db/migrate db/changelog Migrations
  echo "-- base" > sql/migrations/0001_pedidos.sql
  echo "# base" > db/migrate/001_x.rb
  echo "<!-- base -->" > db/changelog/changelog.xml
  echo "// base" > Migrations/20240101_Init.cs
  echo "// snapshot" > Migrations/AppDbContextModelSnapshot.cs
  git add -A
  git commit -qm base
  git update-ref refs/remotes/origin/main HEAD
)

protect() { # protect <caminho relativo> <esperado> <descrição>
  local input
  input="$(file_input "$TMP/$1")"
  expect "$2" "$3" bash -c 'printf "%s" "$1" | CLAUDE_PROJECT_DIR="$2" FLOW_ACTIVE=1 bash "$3"' _ "$input" "$TMP" "$HOOKS/protect-files.sh"
}

protect sql/migrations/0001_pedidos.sql 2 "bloqueia editar migration SQL existente"
protect db/migrate/001_x.rb 2 "bloqueia editar migration Rails existente"
protect db/changelog/changelog.xml 2 "bloqueia editar changelog Liquibase existente"
protect Migrations/20240101_Init.cs 2 "bloqueia editar migration EF Core existente"
protect Migrations/AppDbContextModelSnapshot.cs 0 "libera o ModelSnapshot do EF Core"
protect sql/migrations/0002_nova.sql 0 "libera criar migration nova"
protect src/app.py 0 "libera código comum"

# Fora do fluxo automático (FLOW_ACTIVE vazio), o hook de migration não bloqueia.
input="$(file_input "$TMP/sql/migrations/0001_pedidos.sql")"
expect 0 "fora do fluxo, migration existente não é bloqueada" \
  bash -c 'printf "%s" "$1" | CLAUDE_PROJECT_DIR="$2" FLOW_ACTIVE= bash "$3"' _ "$input" "$TMP" "$HOOKS/protect-files.sh"

# Falha fechada: sem jq, o hook de arquivos bloqueia.
input="$(file_input "$TMP/src/app.py")"
expect 2 "sem jq, protect-files bloqueia" \
  bash -c 'printf "%s" "$1" | env PATH=/usr/bin:/bin CLAUDE_PROJECT_DIR="$2" bash "$3"' _ "$input" "$TMP" "$HOOKS/protect-files.sh"

echo "hooks: $PASSES ok, $FAILS falha(s)"
[ "$FAILS" = 0 ]
