#!/usr/bin/env bash
# Gate determinístico: nenhum LLM aqui. Falhou = não segue.
# O mesmo comando roda nos agentes (coder/debugger) e no orquestrador.
set -euo pipefail

SLN="${SLN:-}"   # opcional: caminho do .sln (se vazio, o dotnet procura no diretório atual)

dotnet restore ${SLN:+"$SLN"} --nologo -v q
dotnet format  ${SLN:+"$SLN"} --no-restore                 # aplica a formatação (o CI só verifica)
dotnet build   ${SLN:+"$SLN"} -c Release --no-restore -warnaserror --nologo
dotnet test    ${SLN:+"$SLN"} -c Release --no-build --nologo

# Frontend (Angular): descomente e ajuste, se o repositório tiver.
# (cd src/web && npm ci && npm run lint && npm test -- --watch=false --browsers=ChromeHeadless && npm run build)
