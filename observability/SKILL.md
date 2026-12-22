---
name: observability
description: Use quando a tarefa cria ou altera rota, job, consumidor de fila, integração externa ou fluxo de negócio, ou quando precisa de log, métrica, trace ou health check. Define logs estruturados em JSON com correlação, métricas Prometheus (RED, recursos e negócio), traces OpenTelemetry e a exportação para Datadog, Grafana Loki e Tempo, Elastic e similares. Exportador e destino são decisões humanas.
user-invocable: false
---

# Observabilidade: logs, métricas e traces desde o início

Observabilidade nasce junto com a funcionalidade, não depois. Esta skill define o que toda entrega emite e como isso chega às ferramentas. Ela não escolhe o destino (Datadog, Grafana, Elastic, outro): isso é decisão humana. O que ela garante é que a aplicação emite no padrão neutro, e a troca de destino vira configuração.

## 1. Padrão neutro: OpenTelemetry

- **Traces e métricas**: OpenTelemetry (OTLP). Um coletor ou o próprio SDK envia para qualquer destino. Datadog, Grafana, Elastic e New Relic aceitam OTLP.
- **Métricas que alguém raspa**: Prometheus, no endpoint `/metrics`, quando o projeto já usa Prometheus ou a decisão humana escolher esse caminho. Métricas via OTLP e via Prometheus não devem duplicar o mesmo contador.
- **Logs**: JSON em uma linha por evento, na saída padrão (stdout). A aplicação não grava arquivo de log. Quem coleta (Promtail, Grafana Alloy, Datadog Agent, Fluent Bit) é infraestrutura.
- Se o repositório já tem uma biblioteca de log, métrica ou trace, use-a. Cite `arquivo:linha`. Nunca introduza uma segunda biblioteca para a mesma função.

Bibliotecas comuns por stack, para referência quando o repositório não tem nenhuma:

| Stack | Log estruturado | Métricas | Traces |
| --- | --- | --- | --- |
| .NET | Serilog com saída JSON | OpenTelemetry.Metrics + exporter Prometheus | OpenTelemetry.Instrumentation.* |
| Python | structlog (ou logging com JSON) | prometheus_client ou opentelemetry-sdk | opentelemetry-sdk + instrumentação |
| Go | log/slog (JSON handler) | prometheus/client_golang ou otel/metric | go.opentelemetry.io/otel |
| Rust | tracing + tracing-subscriber (json) | metrics + metrics-exporter-prometheus | tracing-opentelemetry |
| Java | SLF4J + Logback com logstash-encoder | Micrometer (registry Prometheus) | OpenTelemetry Java agent |

Se o card pede uma biblioteca que não está na tabela e não está no repositório, registre `HUMANO:` com as opções.

## 2. Formato do log

Cada linha é um objeto JSON com estes campos:

| Campo | Regra |
| --- | --- |
| `timestamp` | ISO 8601 em UTC, com milissegundos |
| `level` | `DEBUG`, `INFO`, `WARN`, `ERROR`. `FATAL` só em falha que derruba o processo |
| `message` | Texto curto e fixo. Os dados variáveis vão em campos, não concatenados na mensagem |
| `service` | Nome do serviço (vem de configuração, não é fixo no código) |
| `env` | Ambiente: `local`, `dev`, `staging`, `prod` |
| `version` | Versão ou SHA do build |
| `trace_id`, `span_id` | Quando há trace ativo. Permite ligar log e trace no Datadog ou no Grafana |
| `correlation_id` | Identificador da requisição ou da mensagem. Propague o que chegou no header (ex.: `X-Correlation-Id`) e gere um se não chegou |
| `tenant_id` | Em multi-tenant, sempre. Veja `db-schema-design` |
| `error.type`, `error.message`, `error.stack` | Só em `ERROR`. Stack trace fica em campo, não na mensagem |

Regras:
- **Nunca** logue segredo, senha, token, connection string, cabeçalho `Authorization`, número de cartão ou dado pessoal sensível (CPF, e-mail completo em log de `INFO`). Mascare (ex.: `***` ou últimos 4 dígitos) ou não logue.
- Um evento de negócio tem nome estável: `pedido.criado`, `pagamento.recusado`. Não mude o nome de um evento depois que ele está em produção sem avisar quem consome.
- Log de `DEBUG` não vai para produção por padrão. O nível é configurado por variável de ambiente, ex.: `LOG_LEVEL`.
- Log dentro de laço apertado ou por item de lote é amostragem ou resumo, nunca um evento por iteração.

## 3. Métricas

Toda rota exposta, job e consumidor emite, no mínimo, as métricas RED:

- **Rate**: `http_requests_total{route, method, status}`. Contador.
- **Errors**: a mesma série, filtrando `status` 5xx. Não crie uma métrica separada de erro.
- **Duration**: `http_request_duration_seconds{route, method}`. Histograma, com buckets adequados ao SLO. Não use média.

Para consumidores de fila e jobs:
- `messages_processed_total{queue, outcome}` (`ok`, `retry`, `dead_letter`).
- `processing_duration_seconds{queue}`.
- `queue_lag{queue}` (gauge), quando o broker expõe o atraso.

Para integrações externas (pagamento, e-mail, API de terceiros):
- `external_calls_total{dependency, outcome}` e `external_call_duration_seconds{dependency}`.
- Circuit breaker aberto ou retry esgotado vira métrica própria.

Métricas de negócio (a skill sugere; o time escolhe):
- Um contador por evento de negócio relevante: `pedidos_criados_total{status}`. Só o que alguém vai olhar em painel ou alerta.

Regras de nomenclatura:
- `snake_case`, com unidade no nome (`_seconds`, `_bytes`, `_total` para contador).
- **Cardinalidade**: label nunca recebe valor sem limite (ID de usuário, ID de pedido, e-mail, URL com parâmetro). Use o **template da rota** (`/pedidos/{id}`), nunca a URL crua. Um label com ID de usuário é BLOCKER: explode o custo do Prometheus e do Datadog.
- Tenant como label só se o número de tenants for pequeno e conhecido. Caso contrário, fica no log e no trace, não na métrica.

Recursos (quando o runtime não expõe por padrão):
- Pool de conexões do banco: em uso, ocioso, espera.
- Tamanho de fila interna, quando existe.

## 4. Health checks

- `GET /health/live`: o processo está de pé. Não toca em dependência.
- `GET /health/ready`: pronto para receber tráfego. Verifica banco e dependências críticas, com timeout curto.
- Os dois endpoints são **públicos para a infraestrutura** e não expõem detalhe de dependência. A resposta é `200`/`503` com corpo mínimo. Veja `auth-and-secrets` para a classificação de rota: health check é a exceção "pública" e precisa de justificativa no plano.
- `/metrics` não é público. Fica em porta interna ou atrás de rede privada, decisão de infraestrutura. O plano registra `HUMANO:` quando o projeto não define como ele é exposto.

## 5. Traces

- Um span por requisição de entrada (servidor), por chamada externa (cliente), por consulta ao banco (quando a instrumentação existe) e por publicação e consumo de mensagem.
- O contexto de trace viaja nos headers HTTP (`traceparent`) e nos headers da mensagem (Kafka, RabbitMQ). Sem isso, o trace quebra na fila.
- Atributo de span segue as convenções semânticas do OpenTelemetry (`http.route`, `db.system`, `messaging.system`). Não coloque segredo nem dado pessoal em atributo.

## 6. Exportação para as ferramentas de mercado

A aplicação não conhece o destino. Ela envia para o **coletor** (OTLP), e o coletor decide para onde vai. A decisão de destino vai para o humano.

| Destino | Logs | Métricas | Traces |
| --- | --- | --- | --- |
| Datadog | Datadog Agent (coleta stdout) ou OTLP | OTLP ou Prometheus scrape | OTLP |
| Grafana Cloud / stack própria | Loki (via Alloy ou Promtail) | Prometheus (remote write ou scrape) | Tempo (OTLP) |
| Elastic | Filebeat ou OTLP | OTLP | OTLP (APM) |
| Outro | OTLP ou stdout JSON | Prometheus ou OTLP | OTLP |

Como registrar a decisão:
- Se o destino não está definido no repositório, o plano escreve `HUMANO: escolher o destino de logs, métricas e traces (Datadog, Grafana/Loki/Tempo, Elastic, outro). Opções: ...` e a entrega fica sem exportação ativa. Os logs e as métricas continuam sendo emitidos no padrão neutro, para que a escolha seja só configuração.
- A URL do coletor e a chave da ferramenta são **segredos**: vêm de variável de ambiente (`OTEL_EXPORTER_OTLP_ENDPOINT`, `DD_API_KEY`), nunca no código. Veja `auth-and-secrets`.
- Variáveis padrão do OpenTelemetry (`OTEL_SERVICE_NAME`, `OTEL_EXPORTER_OTLP_ENDPOINT`, `OTEL_RESOURCE_ATTRIBUTES`) são preferidas, porque funcionam em qualquer destino.

## 7. Configuração

Variáveis novas vão para o plano na seção **Observabilidade**, para o `documenter` registrar em `docs/observabilidade.md`:
- `LOG_LEVEL`, `LOG_FORMAT` (`json` por padrão; `text` só em desenvolvimento local).
- `OTEL_SERVICE_NAME`, `OTEL_EXPORTER_OTLP_ENDPOINT`, `OTEL_TRACES_SAMPLER` (com razão para o percentual de amostragem).
- Porta ou rota do `/metrics`.

Nenhum valor real vai para o documento. Só o nome, a função e um exemplo de formato.

## 8. Checklist para o revisor

- [ ] Toda rota, job e consumidor nova emite as métricas RED ou a equivalente.
- [ ] Nenhum label de métrica tem valor sem limite (ID, e-mail, URL crua). Label com ID de usuário é BLOCKER.
- [ ] Logs saem em JSON na saída padrão, com `correlation_id`, `trace_id` quando há trace e `tenant_id` em multi-tenant.
- [ ] Nenhum segredo, token, connection string ou dado pessoal sensível aparece em log, atributo ou métrica. Isso é BLOCKER.
- [ ] Health checks existem, e `/health/ready` não expõe detalhe de dependência.
- [ ] `/metrics` não está em rota pública sem decisão humana.
- [ ] URL do coletor e chave da ferramenta vêm de variável de ambiente.
- [ ] Destino não definido gera `HUMANO:`, e a entrega continua emitindo no padrão neutro.
- [ ] Teste cobre que o log sai em JSON e que a métrica é incrementada no caminho de sucesso e de erro.

## 9. Saída no plano

Preencha a seção `## Observabilidade` com: os logs e eventos novos (nome e campos), as métricas novas (nome, tipo e labels, com a justificativa dos labels), os spans relevantes, o health check afetado e as variáveis de ambiente novas. Se a tarefa não emite nada novo nem altera fluxo observável, escreva `N/A: a tarefa não altera comportamento observável.`
