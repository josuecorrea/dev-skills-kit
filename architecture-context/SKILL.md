---
name: architecture-context
description: "Antes de planejar, descobre se o projeto já existe e qual arquitetura ele usa. Projeto existente: extrai os padrões do código e obriga a segui-los. Projeto novo: propõe uma arquitetura compatível com o problema, sem padrão fixo, e marca a decisão para aprovação humana. Use no início de qualquer planejamento."
user-invocable: false
---

# Contexto de arquitetura

O objetivo é não impor arquitetura. Ela sai do contexto do problema e do que o repositório já faz.

## 1. Classifique o projeto

**EXISTING** se o repositório tem código de aplicação: manifesto de build (`*.sln`, `*.csproj`, `package.json`, `pom.xml`, `build.gradle`, `go.mod`, `pyproject.toml`, `Cargo.toml`) com fontes ao lado, ou diretórios `src/` com código.

**NEW** se não há código de aplicação, só documentação, configuração ou um esqueleto vazio.

Na dúvida entre os dois, use **NEW** e registre em Premissas.

## 2a. Projeto EXISTING: extraia e siga os padrões

Leia o repositório inteiro, não só a área da mudança. Registre:
- organização em camadas ou módulos (onde fica a lógica, a entrada, o acesso a dados);
- como a entrada chega (controller, endpoint, consumer, job, CLI) e como a resposta e os erros são devolvidos;
- como o acesso a dados é feito e como as migrations são versionadas;
- mensageria, cache, autenticação e multi-tenancy, **somente se o código já os usa**;
- como os testes são organizados e nomeados, e quais tipos existem (unitário, integração, contrato).

Cite pelo menos um exemplo real por padrão, com `caminho/arquivo:linha`.

A mudança deve seguir esses padrões. Um desvio só entra no plano com justificativa em Premissas e marca `RISK: HIGH`. Não introduza um padrão que o repositório não usa, mesmo que seja o "recomendado" em outro lugar.

## 2b. Projeto NEW: proponha a arquitetura pelo problema

Não aplique padrão nenhum por padrão. Antes de escolher, responda:
- qual é o problema e quais requisitos não funcionais importam (volume, latência, consistência, integrações, multi-tenancy, equipe, prazo);
- o que é mais difícil de mudar depois (fronteiras, modelo de dados, contratos).

Escolha a arquitetura mais simples que atenda a esses requisitos. Exemplos de opções, sem ordem de preferência:
- serviço com camadas simples (API, regra, acesso a dados) para CRUD com regra modesta;
- monólito modular, quando há vários domínios, mas uma equipe e um deploy;
- serviços separados com mensageria, quando há integração assíncrona real entre domínios ou escala independente comprovada;
- funções sob demanda, para carga irregular e sem estado.

**CQRS, Event Sourcing e mensageria só entram com justificativa explícita**: modelos de leitura e escrita que divergem de verdade, ou requisito de auditoria por eventos. "É o padrão do kit" não é justificativa.

Registre no plano uma seção **Arquitetura proposta** com: escolha, motivo ligado a um requisito, alternativas descartadas e o que seria difícil mudar depois.

Num projeto **EXISTING**, a mesma seção **Arquitetura proposta** lista os padrões que a mudança segue, cada um com `caminho/arquivo:linha` de um exemplo real. Não escreva escolha nova. Se a mudança exigir um desvio, registre-o aqui e em Premissas, com `RISK: HIGH`.

## 3. Saída obrigatória

Escreva na primeira linha do plano:
- `ARCH: EXISTING` ou `ARCH: NEW`.

Projeto NEW **sempre** gera `RISK: HIGH`, porque a arquitetura precisa de aprovação humana antes do merge.
