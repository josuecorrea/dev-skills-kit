---
name: debug-build-failure
description: Procedimento para diagnosticar e corrigir falha de build, teste ou formatação (.NET, Python, Rust, Go, Java) a partir de um log (reproduzir, isolar, causa raiz, correção mínima). Use quando o gate falhar.
---

# Corrigindo uma falha do gate

1. **Leia o log do começo da falha, não do fim.** O primeiro erro costuma causar os demais (em C#, o primeiro `error CS...` do build).
2. **Reproduza** com o comando mínimo da stack: .NET `dotnet test --filter "FullyQualifiedName~NomeDoTeste"`; Python `pytest -k nome`; Rust `cargo test nome`; Go `go test -run Nome ./pkg`; Maven `mvn -Dtest=Nome test`; Gradle `./gradlew test --tests Nome`. Se não reproduzir, pare e reporte (pode ser flaky ou depender de ambiente).
3. **Isole**: o erro está no código novo, no teste novo ou numa interação com código antigo? `git diff origin/main --stat` mostra o que mudou.
4. **Causa raiz**, em uma frase, antes de editar. Se a frase for "o teste está errado", prove com o plano ou com o código de produção.
5. **Menor correção possível.** Não refatore, não "aproveite para melhorar".
6. **Rode `scripts/gate.sh`** inteiro, não só o teste que falhou.

## Proibido
- Apagar, comentar, marcar `Skip` ou afrouxar assert de um teste para ele passar.
- Suprimir warning (`#pragma warning disable`, `<NoWarn>`) para passar o `-warnaserror`, a menos que o warning seja comprovadamente falso e você explique.
- Mexer em `.github/`, `.claude/`, migrations já existentes.

## Padrões comuns
| Sintoma | Primeira hipótese |
| --- | --- |
| formatador reformata arquivos (`dotnet format`, `ruff format`, `cargo fmt`, `gofmt`) | rode o formatador da stack e inclua o resultado |
| Teste de integração passa local, falha no gate | dependência de ordem, porta fixa, dado compartilhado entre testes |
| `NU1605`/`NU1608` | conflito de versão de pacote; alinhe a versão, não suprima |
| Falha só em `-c Release` | código atrás de `#if DEBUG`, ou warning tratado como erro |
