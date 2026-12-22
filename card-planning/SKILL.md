---
name: card-planning
description: Procedimento para transformar um card (história, bug ou tarefa) em plano técnico verificável, com critérios de aceite, plano de testes e classificação de risco LOW/HIGH. Use ao planejar qualquer card.
---

# Planejando um card

## 1. Entenda antes de planejar
- Reescreva o objetivo em uma frase. Se não couber em uma frase, o card tem mais de uma tarefa: planeje só a primeira entrega útil e registre o resto em "Riscos".
- Localize no código o ponto de entrada (endpoint, consumidor de mensagens, comando, job) e os testes vizinhos. Planeje seguindo o padrão observado pela skill `architecture-context`.

## 2. Critérios de aceite
Cada critério precisa ser **verificável por um teste ou comando**. Ruim: "o cálculo deve estar correto". Bom: "dado item de R$ 100 com desconto de 10%, o total do pedido é R$ 90 (teste `Sales.Orders.ApplyDiscountTests`)".

## 3. Ambiguidade
Ninguém responderá. Escolha a leitura mais conservadora (a que muda menos coisa e é mais fácil de reverter) e escreva em **Premissas**.

## 4. Risco: classifique HIGH se qualquer item abaixo for verdadeiro
- Cria ou altera migration, ou mexe em isolamento de tenant (filtros, políticas de banco)
- Autenticação, autorização, tokens, permissões
- Cálculo fiscal, tributário, financeiro, ou emissão de documento fiscal
- Contrato de mensagem ou API pública (quebra de compatibilidade, renomear campo, mudar tópico)
- Infra: Dockerfile, compose, workflows, deploy, variáveis de ambiente
- Apaga ou transforma dados existentes
- Toca mais de 15 arquivos
- Você não conseguiu entender uma parte relevante do código

- Projeto `ARCH: NEW` (arquitetura proposta precisa de aprovação humana)

Caso contrário, LOW. Na dúvida, HIGH. HIGH não impede a execução: apenas exige revisão humana antes do merge.

## 5. Plano de testes
Liste os testes a criar ou alterar (unitário, integração com Testcontainers, contrato), com o nome sugerido e o cenário. Inclua ao menos um caso de borda e um caso de erro.
