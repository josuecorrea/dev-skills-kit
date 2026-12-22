#!/usr/bin/env bash
# stack.sh — detecta a stack do projeto pelos manifestos da raiz.
# Carregado por gate.sh e dev-flow.sh (source). Não executa nada sozinho.
#
# Stacks reconhecidas (uma linha cada em detect_stacks):
#   dotnet   *.sln, *.slnx, *.csproj         maven   pom.xml
#   gradle   build.gradle(.kts)       go      go.mod
#   rust     Cargo.toml               python  pyproject.toml, requirements.txt, setup.py
#
# Monorepo ou stack fora da lista: defina GATE=seu/comando no dev-flow.sh e
# edite o bloco da stack em gate.sh.

_has() { compgen -G "$1" >/dev/null 2>&1; }

# Imprime uma stack por linha, na ordem fixa acima. Vazio = nada reconhecido.
detect_stacks() {
  local d="${1:-.}"
  if _has "$d/*.sln" || _has "$d/*.slnx" || _has "$d/*.csproj"; then echo dotnet; fi
  if _has "$d/pom.xml"; then echo maven; fi
  if _has "$d/build.gradle" || _has "$d/build.gradle.kts" \
     || _has "$d/settings.gradle" || _has "$d/settings.gradle.kts"; then echo gradle; fi
  if _has "$d/go.mod"; then echo go; fi
  if _has "$d/Cargo.toml"; then echo rust; fi
  if _has "$d/pyproject.toml" || _has "$d/requirements.txt" || _has "$d/setup.py"; then echo python; fi
  return 0
}

# Ferramentas Bash do validator (somente leitura): só testes e build, sem publicar nem instalar.
stack_check_tools_for() {
  case "$1" in
    dotnet) echo "Bash(dotnet test *)"; echo "Bash(dotnet build *)" ;;
    maven)  echo "Bash(mvn test *)"; echo "Bash(mvn verify *)" ;;
    gradle) echo "Bash(./gradlew test *)"; echo "Bash(./gradlew build *)" ;;
    go)     echo "Bash(go test *)"; echo "Bash(go vet *)" ;;
    rust)   echo "Bash(cargo test *)"; echo "Bash(cargo check *)"; echo "Bash(cargo clippy *)" ;;
    python) echo "Bash(pytest *)"; echo "Bash(python -m pytest *)" ;;
  esac
  return 0
}

# Ferramentas Bash liberadas ao coder/validator para cada stack (formato do Claude Code).
stack_tools_for() {
  case "$1" in
    dotnet) echo "Bash(dotnet *)" ;;
    maven)  echo "Bash(mvn *)" ;;
    gradle) echo "Bash(./gradlew *)"; echo "Bash(gradle *)" ;;
    go)     echo "Bash(go *)"; echo "Bash(gofmt *)" ;;
    rust)   echo "Bash(cargo *)" ;;
    python) echo "Bash(ruff *)"; echo "Bash(pytest *)"; echo "Bash(python -m pytest *)" ;;
  esac
  return 0
}
