#!/usr/bin/env bash
# Roda NO SERVIDOR (copie para /srv/app/deploy.sh). Uso: ./deploy.sh vX.Y.Z
# Requer um docker-compose.yml que use a variável APP_TAG na imagem, por exemplo:
#   image: ghcr.io/<owner>/<repo>:${APP_TAG}
# Rollback troca a imagem; ele só é seguro porque as migrations seguem expand/contract
# (skill ef-migration-safety): o código da versão anterior continua funcionando com o esquema novo.
set -euo pipefail

TAG="${1:?uso: ./deploy.sh vX.Y.Z}"
[[ "$TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "tag inválida: $TAG" >&2; exit 1; }

APP_DIR="${APP_DIR:-/srv/app}"
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1:8080/health}"
cd "$APP_DIR"

PREV="$(cat .current_tag 2>/dev/null || true)"
echo "Deploy $TAG (anterior: ${PREV:-nenhuma})"

export APP_TAG="$TAG"
docker compose pull
docker compose up -d --remove-orphans

for _ in $(seq 1 30); do
  if curl -fsS "$HEALTH_URL" >/dev/null 2>&1; then
    echo "$TAG" > .current_tag
    echo "Saudável: $TAG no ar"
    exit 0
  fi
  sleep 5
done

echo "Health check falhou em $HEALTH_URL" >&2
if [ -n "$PREV" ]; then
  export APP_TAG="$PREV"
  docker compose up -d --remove-orphans
  echo "Rollback para $PREV" >&2
fi
exit 1
