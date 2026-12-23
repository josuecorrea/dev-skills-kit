#!/usr/bin/env bash
# PreToolUse (Bash): barra comandos que um agente de código nunca deve rodar.
# Melhor esforço sobre texto de comando; a barreira "dura" são as regras `permissions.deny`
# e o fato de que push/PR/merge acontecem fora do agente, no dev-flow.sh.
set -u

INPUT="$(cat)"
CMD="$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')"
[ -z "$CMD" ] && exit 0

deny() { # deny <regex> <motivo>
  if printf '%s' "$CMD" | grep -Eiq "$1"; then
    echo "Bloqueado (guard-bash): $2" >&2
    exit 2
  fi
}

SEP='(^|[;&|(`]|[[:space:]])'

deny "${SEP}git[[:space:]]+(-C[[:space:]]+[^[:space:]]+[[:space:]]+)?(push|merge|rebase|reset[[:space:]]+--hard|clean[[:space:]]+-[a-z]*f|checkout[[:space:]]+(main|master))" \
     "git push/merge/rebase/reset --hard/clean -f são feitos só pelo orquestrador"
deny "${SEP}gh[[:space:]]+(pr[[:space:]]+(create|merge|close|edit)|release|repo|workflow|secret|variable|api)" \
     "o GitHub é operado só pelo orquestrador"
deny "${SEP}(ssh|scp|sftp|rsync)[[:space:]]" \
     "agentes não acessam servidores"
deny "dotnet[[:space:]]+ef[[:space:]]+database[[:space:]]+update" \
     "migrations são aplicadas pelo pipeline, não pelo agente"
deny "${SEP}alembic[[:space:]]+(upgrade|downgrade)" \
     "migrations são aplicadas pelo pipeline, não pelo agente (alembic)"
deny "${SEP}manage\.py[[:space:]]+(migrate|flush|sqlflush)" \
     "migrations são aplicadas pelo pipeline, não pelo agente (django)"
deny "${SEP}(rake|bundle[[:space:]]+exec[[:space:]]+rake)[[:space:]]+db:(migrate|rollback|drop|reset)" \
     "migrations são aplicadas pelo pipeline, não pelo agente (rails)"
deny "${SEP}flyway[[:space:]]+(migrate|clean|undo)" \
     "migrations são aplicadas pelo pipeline, não pelo agente (flyway)"
deny "${SEP}liquibase[[:space:]]+(update|rollback|drop-all)" \
     "migrations são aplicadas pelo pipeline, não pelo agente (liquibase)"
deny "${SEP}migrate[[:space:]].*[[:space:]](up|down|drop|force)([[:space:]]|$)" \
     "migrations são aplicadas pelo pipeline, não pelo agente (golang-migrate)"
deny "${SEP}sqlx[[:space:]]+migrate[[:space:]]+(run|revert)" \
     "migrations são aplicadas pelo pipeline, não pelo agente (sqlx)"
deny "(curl|wget)[^|]*\|[[:space:]]*(sudo[[:space:]]+)?(ba|z)?sh" \
     "não execute scripts baixados da internet"
deny "${SEP}rm[[:space:]]+-[a-z]*r[a-z]*[[:space:]]+(/|~|\\\$HOME|\.\.)([[:space:]]|/|\$)" \
     "remoção recursiva fora do projeto"
deny "${SEP}(docker|podman)[[:space:]]+(push|login)" \
     "publicação de imagem é feita pelo pipeline"

exit 0
