---
name: db-schema-design
description: Use quando a tarefa cria ou altera tabelas, colunas, chaves ou índices. Define nomenclatura, tipos, chaves e quais campos indexar, com sugestão conforme o tipo da aplicação (API transacional, multi-tenant, relatórios, fila ou outbox). A convenção do repositório prevalece; num projeto novo, a convenção é decisão humana.
user-invocable: false
---

# Modelagem de banco: nomes, tipos, chaves e índices

Esta skill define **como** o esquema é desenhado. Como a migração é aplicada com segurança, o que é lock, backfill e expand/contract, está em `ef-migration-safety`.

## 1. Nomenclatura

- **Repositório com tabelas**: copie a convenção existente, observando singular ou plural, `snake_case` ou `PascalCase`, prefixos e nome da coluna de chave. Cite um exemplo `arquivo:linha` ou a migração que mostra o padrão. Se as tabelas existentes divergem entre si, siga a mais recente e registre em Premissas.
- **Projeto novo**: proponha uma convenção no plano e marque `HUMANO: aprovar a convenção de nomes do banco (tabelas no plural ou singular, snake_case, nome da chave primária)`. Depois da aprovação, a convenção vai para `CLAUDE.md`, seção **Banco de dados**.
- Nome de coluna descreve o conteúdo, não o tipo (`criado_em`, não `data1`). Chave estrangeira usa o nome da tabela referenciada no singular mais `_id` (`pedido_id`), salvo convenção diferente do repositório.

## 2. Tipos e restrições

- Chave primária com o mesmo tipo e o mesmo padrão em todas as tabelas do projeto.
- Datas e horários com fuso ou em UTC, conforme o restante do projeto. Dinheiro em decimal com precisão explícita, nunca em ponto flutuante.
- `NOT NULL` por padrão. Coluna anulável precisa de motivo no plano.
- Chave natural única (CPF, código do produto por tenant, e-mail) tem restrição `UNIQUE` no banco, não só validação na aplicação.

## 3. Quais campos indexar

Um índice só entra se houver um **caminho de acesso concreto** que o justifica. Para cada índice proposto, o plano diz: tabela, colunas, a consulta ou regra que o usa e o custo de escrita.

Indexe:
- **Chave estrangeira**: a coluna que referencia outra tabela. Sem ela, deletar ou atualizar a tabela pai varre a filha.
- **Colunas de filtro, junção e ordenação** que as consultas do código usam com frequência. Cite a consulta (`arquivo:linha`).
- **Chave natural única**, por meio da restrição `UNIQUE`.

Não indexe:
- Booleano ou coluna de poucos valores sozinha. Se a consulta filtra só um estado raro, considere índice parcial.
- Texto livre sem busca por prefixo ou texto completo.
- Coluna que nenhuma consulta usa, "por garantia".

Em tabela de escrita intensa, cada índice tem custo. Justifique cada um, e prefira menos índices bem escolhidos.

Em migração, crie índices em tabela grande com `CONCURRENTLY` (ver `ef-migration-safety`).

## 4. Sugestão conforme o tipo de aplicação

Identifique o tipo a partir do código e da descrição do card, e registre no plano:

| Tipo | Sugestão |
| --- | --- |
| API transacional (CRUD, OLTP) | Índice em toda chave estrangeira e nos campos de busca que as rotas usam. Restrição única para chaves de negócio. |
| Multi-tenant | Coluna de tenant como **primeira** coluna de todo índice composto. Unicidade sempre combinada com o tenant (`UNIQUE (tenant_id, codigo)`). |
| Relatórios e análise | Poucos índices em tabelas de escrita. Índice em colunas de data nas tabelas grandes. Particionamento é decisão humana (`HUMANO`). |
| Fila, outbox ou eventos | Índice em `(status, criado_em)` para o consumidor. Restrição única no identificador do evento, para idempotência. |
| Leitura pesada ou cache | Índice que cubra a consulta quente (colunas do filtro, da ordenação e da projeção). |

Quando o tipo não estiver claro, escolha o mais conservador (API transacional) e registre em Premissas.

## 5. Saída no plano

Preencha a seção `## Banco de dados` com: a convenção seguida, as tabelas e colunas novas com tipos e restrições, e os índices propostos com a justificativa de cada um. Se a tarefa não toca o esquema, escreva `N/A: a tarefa não altera o esquema do banco.`

Escreva `HUMANO:` para a convenção de nomes de projeto novo e para escolhas de engine, particionamento ou desnormalização.

## 6. Checklist para o revisor

- [ ] Nomes seguem a convenção do repositório (ou a aprovada), sem divergência nova.
- [ ] Toda chave estrangeira nova tem índice, ou a justificativa de não ter.
- [ ] Todo índice novo cita a consulta ou a regra que o usa.
- [ ] Em multi-tenant, a coluna de tenant é a primeira do índice composto.
- [ ] Dinheiro não usa ponto flutuante; chaves naturais têm `UNIQUE`.
