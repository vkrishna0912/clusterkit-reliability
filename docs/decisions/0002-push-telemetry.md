# 0002: Workload clusters push telemetry to the hub

**Status:** accepted (2026-12-06)

## Context
Workload clusters run in customer accounts, have public API endpoints, and live for hours. The hub could pull (Prometheus federation, scraping across accounts) or the clusters could push.

## Decision
Push. Alloy in each workload cluster sends metrics (Prometheus remote write), logs (Loki push) and traces (OTLP) to a single ingestion host on the hub, over TLS with a bearer token for each cluster.

## Consequences
- The hub never needs network access into customer VPCs, and adding a cluster needs no hub config change beyond issuing a token.
- Data is in the hub as soon as it's produced, so it survives the cluster being reaped. Postmortems can use it.
- The hub's ingestion endpoint is internet-facing, so it needs authentication and rate limits (Loki `ingestion_rate_mb`, Prometheus remote-write limits).
