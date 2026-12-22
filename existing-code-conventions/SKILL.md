---
name: existing-code-conventions
description: Convenções de código do repositório-alvo, extraídas do próprio código antes de escrever. Use ao escrever ou revisar código de uma feature em projeto já existente. Não impõe arquitetura.
user-invocable: false
---

# Convenções do código existente

Esta skill não define padrões. Ela manda descobrir os padrões do repositório e segui-los.

## 1. Antes de escrever código
- Localize três implementações parecidas no próprio repositório (ex.: outro handler, outro endpoint, outro serviço) e copie a forma: nomes, camadas, tratamento de erro, logs, validação.
- Se as implementações divergem entre si, siga a mais recente e registre a divergência em Premissas. Não crie uma terceira forma.
- Se o repositório não tem nenhum caso parecido, pare de copiar e volte ao plano: a decisão de padrão novo pertence à skill `architecture-context`.

## 2. Testes
- Use o tipo de teste que o repositório já usa para o mesmo tipo de comportamento (unitário para regra, integração para acesso a dados, contrato para API ou mensagem).
- Nome descreve o comportamento. Um cenário por teste.
- Sem `Skip`, sem `Thread.Sleep` ou espera fixa, sem assert que só repete o mock.

## 3. Estilo e gate
- O formatador e o analisador do projeto definem o estilo. Avisos tratados como erro devem continuar assim.
- Não suprima aviso para passar o gate sem explicar.

## 4. Itens que só valem se o código já os usa
Se o repositório não usa o item, ele não se aplica. Não o introduza.
- Multi-tenancy: a entidade de tenant precisa seguir o mecanismo que o código já tem (filtro global, política de banco, ou verificação explícita).
- Mensageria: publique e consuma pelo mecanismo existente, com a garantia que ele já oferece (transação, outbox, idempotência). Cabeçalhos de correlação, se o código os usa.
- Autenticação e autorização: use o componente já presente, nunca um novo.
