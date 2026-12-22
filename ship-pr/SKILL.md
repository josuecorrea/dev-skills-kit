---
name: ship-pr
description: 'Executa o fluxo completo de agentes (planejar, codar, validar, abrir PR, auto-merge) para um card. Uso manual: /ship-pr "texto do card" ou /ship-pr -f card.md'
disable-model-invocation: true
argument-hint: '<texto do card> | -f <arquivo>'
allowed-tools: Bash(scripts/dev-flow.sh *), Write
---

Execute o orquestrador com o card recebido. O texto do card nunca entra no comando do shell: ele é gravado num arquivo, e o orquestrador lê o arquivo.

1. Se os argumentos começarem com `-f`, use o caminho que vem depois de `-f` e pule para o passo 3.
2. Caso contrário, grave o texto recebido, sem alterá-lo, com a ferramenta Write no arquivo `.flow-input/card-<AAAAMMDD-HHMMSS>.md`, na raiz do repositório.
3. Rode `scripts/dev-flow.sh -f <caminho>`.

Ao terminar, diga em no máximo 4 linhas:
- a URL do PR;
- o código de saída: `0` (PR com auto-merge armado), `2` (PR aguardando humano, ou ainda não mergeado quando `WAIT_MERGE=1`) ou `1` (erro do fluxo), com o motivo impresso pelo script;
- o caminho do worktree onde ficaram os artefatos (`.flow/`).

Não reimplemente nada do que o script faz e não rode `git` nem `gh` por conta própria.
