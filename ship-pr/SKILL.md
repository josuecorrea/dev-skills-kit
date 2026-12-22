---
name: ship-pr
description: 'Executa o fluxo completo de agentes (planejar, codar, validar, abrir PR, auto-merge) para um card. Uso manual: /ship-pr "texto do card" ou /ship-pr -f card.md'
disable-model-invocation: true
argument-hint: '<texto do card> | -f <arquivo>'
allowed-tools: Bash(scripts/dev-flow.sh *)
---

Execute o orquestrador com os argumentos recebidos e reporte o resultado.

```bash
scripts/dev-flow.sh $ARGUMENTS
```

Ao terminar, diga em no máximo 4 linhas:
- a URL do PR;
- se o auto-merge foi armado ou se o PR ficou aguardando humano (e o motivo impresso pelo script);
- o caminho do worktree onde ficaram os artefatos (`.flow/`).

Não reimplemente nada do que o script faz e não rode `git`/`gh` por conta própria.
