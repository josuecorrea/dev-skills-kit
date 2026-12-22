#!/usr/bin/env bash
# Gate determinístico: nenhum LLM aqui. Falhou = não segue.
# O mesmo comando roda nos agentes (coder/debugger) e no CI.
#
# GATE_MODE=fix    (padrão) aplica formatação e depois verifica — usado pelos agentes
# GATE_MODE=check  só verifica, sem alterar arquivos — usado pelo CI
set -euo pipefail

GATE_MODE="${GATE_MODE:-fix}"
SLN="${SLN:-}"   # opcional (.NET): caminho do .sln

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/stack.sh
. "$HERE/stack.sh"

gate_dotnet() {
  dotnet restore ${SLN:+"$SLN"} --nologo -v q
  if [ "$GATE_MODE" = check ]; then
    dotnet format ${SLN:+"$SLN"} --verify-no-changes --no-restore
  else
    dotnet format ${SLN:+"$SLN"} --no-restore
  fi
  dotnet build ${SLN:+"$SLN"} -c Release --no-restore -warnaserror --nologo
  dotnet test  ${SLN:+"$SLN"} -c Release --no-build --nologo
}

gate_maven() {
  mvn -B -q verify
}

gate_gradle() {
  local g=./gradlew
  [ -x "$g" ] || g=gradle
  "$g" build --console=plain
}

gate_go() {
  if [ "$GATE_MODE" = check ]; then
    unformatted="$(gofmt -l .)"
    if [ -n "$unformatted" ]; then echo "gofmt: arquivos fora do padrão:" >&2; echo "$unformatted" >&2; exit 1; fi
  else
    gofmt -w .
  fi
  go vet ./...
  go test ./...
}

gate_rust() {
  if [ "$GATE_MODE" = check ]; then
    cargo fmt --all -- --check
  else
    cargo fmt --all
  fi
  cargo clippy --all-targets -- -D warnings
  cargo test
}

gate_python() {
  if [ "$GATE_MODE" = check ]; then
    ruff format --check .
  else
    ruff format .
  fi
  ruff check .
  pytest
}

STACKS="$(detect_stacks .)"
if [ -z "$STACKS" ]; then
  echo "gate: nenhuma stack reconhecida na raiz (manifesto: .sln/.csproj, pom.xml, build.gradle, go.mod, Cargo.toml, pyproject.toml). Veja scripts/stack.sh e CLAUDE.md." >&2
  exit 1
fi

for s in $STACKS; do
  echo "gate: stack $s (modo $GATE_MODE)" >&2
  "gate_$s"
done
