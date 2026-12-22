# Contexto do projeto

> Template. Preencha a stack real do projeto. Os agentes leem este arquivo.

## Stack
- Linguagem e framework: `PREENCHER`
- Persistência: `PREENCHER`
- Outras dependências relevantes: `PREENCHER`

Se o projeto já existe, a arquitetura e os padrões **não** são definidos aqui. Eles são observados no código pela skill `architecture-context`. Se o projeto é novo, a arquitetura é proposta pela mesma skill e aprovada por um humano.

## Comandos
- Gate completo (o mesmo que o orquestrador roda): `scripts/gate.sh`
- Build, testes e formatação: o gate detecta a stack pela raiz (ver `scripts/stack.sh`). Se a stack não estiver na lista, `PREENCHER` em `scripts/gate.sh`.
- No CI, o mesmo gate roda com `GATE_MODE=check` (só verifica, sem alterar arquivos).

## Mapa do código
Uma linha por pasta de código, com link para o README dela. Mantido pelo agente `documenter` a cada entrega.
- (vazio até a primeira entrega)

## Decisões do projeto
Decisões de arquitetura e outras que quem chega ao projeto precisa conhecer. Uma entrada por decisão, com motivo. Mantido pelo agente `documenter`; o revisor humano confere antes do merge.
- (vazio até a primeira entrega)

## Regras inegociáveis
- Nunca rode `git push`, `git merge`, `git rebase` nem `gh ...`: o orquestrador (`scripts/dev-flow.sh`) faz commit, push, PR e merge.
- Nunca altere `.env*`, `.github/workflows/**`, `.claude/**` nem migrations já existentes na `main`.
- Todo comportamento novo tem teste. Nunca remova, desative, ignore (`Skip`) ou afrouxe um teste para fazê-lo passar.
- Não existe ninguém para responder perguntas durante a execução. Em caso de ambiguidade, escolha a opção mais conservadora, registre em "Premissas" e siga.
- Mantenha o escopo do plano. Melhorias fora do plano viram uma nota no resumo final, não código.
- Commits e títulos de PR seguem Conventional Commits: feat, fix, perf, refactor, docs, test, chore, build, ci.
