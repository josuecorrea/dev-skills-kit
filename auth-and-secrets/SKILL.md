---
name: auth-and-secrets
description: Use quando a tarefa cria ou altera rota, endpoint, controller ou job que expõe dados, ou quando envolve credencial, connection string, usuário e senha, chave de API ou qualquer segredo. Decide quais rotas exigem autenticação e onde os segredos ficam. O tipo de autenticação e o local de armazenamento são decisões humanas.
user-invocable: false
---

# Autenticação e segredos

Duas regras guiam tudo aqui: **o padrão é exigir autenticação** e **segredo nunca vai para o código**. Esta skill não escolhe tipo de autenticação nem local de armazenamento sozinha: ela descobre o que o repositório já usa e, quando não há decisão, pede a decisão humana.

## 1. Classifique cada rota nova ou alterada

Para cada rota, endpoint, controller ou job exposto, escreva no plano uma linha:

- **Pública**: não expõe dado de usuário nem executa ação. Exemplos: health check, versão da API. Precisa de justificativa escrita.
- **Autenticada**: qualquer outro caso. É o padrão.
- **Autorizada por papel**: quando a ação é restrita a um papel ou dono do dado (ex.: só o próprio usuário lê o pedido dele).

Não marque uma rota como pública por omissão. Se a rota não tem atributo ou middleware de autenticação e você não sabe se ela é pública, trate como autenticada e registre a dúvida em Premissas.

## 2. Mecanismo de autenticação

1. Procure no repositório o mecanismo que já existe (middleware, filtro, decorator, `[Authorize]`, guard, interceptor, validação de token). Se existe, use-o. Cite `arquivo:linha`.
2. Se não existe nenhum mecanismo e a tarefa exige autenticação, **não implemente um**. Escreva no plano, na seção `## Decisões para humano`, uma linha começando com `HUMANO:` listando as opções com uma frase de trade-off cada, por exemplo:
   - `HUMANO: escolher o mecanismo de autenticação. Opções: token JWT (stateless, revogação exige lista), sessão no servidor (revogação simples, exige armazenamento), OAuth/OIDC com provedor externo (delega cadastro e senha, depende de provedor), chave de API (simples para integração de máquina, fraca para usuário final).`
3. Enquanto a decisão não for tomada, a rota nova fica **fora do PR** e a tarefa registra isso no plano. Não exponha a rota sem autenticação como solução provisória.

## 3. Segredos e configuração

Segredo inclui: connection string, usuário e senha, chave de API, token, certificado privado, salt, chave de assinatura.

- **Nunca** escreva o valor de um segredo em código, teste, fixture, `appsettings` commitado, log, mensagem de erro ou documentação.
- O código lê o segredo de **variável de ambiente**, com nome em `UPPER_SNAKE_CASE` que diz o que é (`DB_CONNECTION_STRING`, `PAGAMENTOS_API_KEY`). Falhe na inicialização se a variável obrigatória faltar, em vez de usar um valor padrão.
- Se o `CLAUDE.md` já define onde os segredos ficam (ambiente local, gerenciador de segredos, secrets do CI), siga essa definição.
- Se não define, escreva `HUMANO: definir onde os segredos ficam em cada ambiente (arquivo local fora do git, gerenciador de segredos, secrets do CI). Opções: ...`. Não escolha sozinho.
- Ao introduzir variável nova, registre o nome no plano para que o `documenter` a inclua em `docs/configuracao.md`: nome, para que serve, se é obrigatória e um formato de exemplo **sem valor real**.
- Nunca altere arquivos `.env*`. Eles são protegidos pelo hook e contêm valores reais.

## 4. Checklist para o revisor

- [ ] Toda rota nova ou alterada tem classificação no plano; as públicas têm justificativa.
- [ ] Nenhuma rota exposta foi criada sem o mecanismo de autenticação do repositório ou sem decisão humana registrada.
- [ ] Nenhum valor de segredo aparece no diff, nem em teste, nem em log.
- [ ] A configuração lê a variável de ambiente e falha se ela faltar.
- [ ] Toda variável nova está no plano para entrar em `docs/configuracao.md`.

## 5. Saída no plano

Preencha a seção `## Segurança` do plano com: a classificação de cada rota, o mecanismo usado (ou a ausência dele) e as variáveis de ambiente novas. Se a tarefa não toca nada disso, escreva `N/A: a tarefa não expõe rota nem manipula segredo.`
