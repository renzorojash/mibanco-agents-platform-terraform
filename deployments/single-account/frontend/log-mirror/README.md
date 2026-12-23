# Agent logs for the web backend

The existing table `mibanco-agentic-platform-metrics-dev` is read as a Terraform data source; it is not recreated or imported by this change. The frontend root owns an asynchronous CloudWatch Logs subscription, a Lambda writer with a workload boundary, a 14-day encrypted failure queue and a Lambda error alarm. It does not grant the static frontend direct database credentials or create a public read API.

## Sources and privacy

- `/mibanco/observability/agents/dev`: already-filtered OTEL records whose body is `agent.event`, labelled `provenance=filtered-otel`.
- `/aws/codebuild/mibanco-ai-private-deployer-dev`: only JSON records with `real_inference`, labelled `provenance=private-invocation-verification`. These describe actual private worker requests to the three deployed services; they are not agent-native OTEL instrumentation.

The writer reconstructs an allowlisted object. It never stores original messages, questions, answers, retrieved passages, OAuth identifiers/secrets, stack traces or arbitrary attributes. CloudWatch source account/group are validated. Each real execution retains its measured duration and service identity. Historical benchmark records are not backfilled.

## Keys and web queries

- `PK = SERVICE#mibanco.<service>#DAY#YYYY-MM-DD` (UTC day)
- `SK = LOG#<20-digit Unix nanoseconds>#<stable event hash>`
- Fields: `record_type=agent_log`, `service_name`, `timestamp`, `timestamp_ns`, `environment`, `cloud_provider`, `provenance`, `body`, and validated optional `event`, `operation`, `severity_number`, `agent_id`, `run_id`, `event_id`, `duration_ms`, `count`, `trace_id`, `span_id`, `error_type`. From the OTLP group only: `gen_ai_provider_name`, `gen_ai_request_model`, `gen_ai_usage_input_tokens`, `gen_ai_usage_output_tokens` and `mibanco_cost_usd` (estimated by the producer).

Use a backend identity with `dynamodb:Query` scoped to authorized service partitions. Query one service/day, newest first, with a bounded `Limit` and opaque validated `LastEvaluatedKey` pagination. Query adjacent UTC days separately. Do not Scan the table for page loads and do not issue AWS keys to browser JavaScript. Authorization to a service must be checked in the backend before choosing its PK; this is not a multi-tenant security boundary by itself. The three current service names are `platform-assistant`, `document-rag`, and `onboarding-demo`.

```python
response = table.query(
    KeyConditionExpression='PK = :pk AND begins_with(SK, :prefix)',
    ExpressionAttributeValues={
        ':pk': 'SERVICE#mibanco.platform-assistant#DAY#2026-12-07',
        ':prefix': 'LOG#',
    },
    ScanIndexForward=False, Limit=50,
)
```

Records have stable keys so an at-least-once retry overwrites the same event. A failed DynamoDB write fails the invocation: Lambda retries twice within six hours and then sends the source event to the encrypted failure queue. CloudWatch subscription failures and Lambda throttles are separate delivery layers; inspect CloudWatch delivery metrics and the queue. No exactly-once or indefinite-delivery guarantee is made. Account concurrency is limited to 10; AWS requires all 10 remain unreserved, so a function reservation cannot currently be set. The alarm is visible in CloudWatch; no email/SNS recipient is configured.

The table's retention/TTL remains owned by its original provisioner; this change does not delete records or promise automatic expiry. Existing rows of other record types remain untouched. Keep database access private.

## Build and checks

Run `python3 log-mirror/build.py`, `python3 -m unittest discover -s log-mirror/tests -v`, then the frontend Terraform plan/tests. CI verifies deterministic ZIP reproducibility. The Lambda uses the AWS-managed Python runtime and SDK, with no downloaded application dependencies.
