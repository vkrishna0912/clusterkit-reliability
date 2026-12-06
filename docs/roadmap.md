# Roadmap

Each phase ends in something that can be demoed.

## 1. Hub bootstrap (built)
Terraform `terraform/hub`, GitOps `gitops/apps/hub`.
- [ ] First apply; record the time it takes and anything that breaks in problems-i-hit.md
- [ ] Certificates issued (staging, then production)
- [ ] Grafana: hub metrics, `{cluster="hub"}` logs, Tempo datasource connected
- [ ] Later: Argo CD manages its own Helm release; SSO for Argo CD and Grafana (reuse Cognito or GitHub OAuth)

## 2. Sample app on Kubernetes
`charts/sample-app/`, reusing ClusterKit's GHCR images.
- `/metrics` (request count, errors, latency histogram) + OpenTelemetry auto-instrumentation
- `/fault?latency_ms=&error_rate=` toggles for canary and chaos demos
- In-cluster Postgres (CloudNativePG) + Redis: cheap, and they disappear with the cluster
- RED dashboard as code (Grafana sidecar ConfigMap)

## 3. ClusterKit integration (PR to the ClusterKit repo)
- `managed` flag on clusters (opt-in: letting the hub deploy into a customer cluster is a trust decision)
- AWS stack: `clusterkit-<name>-argocd` role (fits the onboarding role's `clusterkit-*` prefix) that trusts only the hub's Argo CD role, + EKS access entry
- `runner.py`: register on READY, deregister before destroy (the reaper's FAILED → destroy path too)
- `gitops/appsets/`: ApplicationSet with a cluster generator on `clusterkit/managed=true`
- Tests next to the existing ones in `backend/tests`

## 4. Telemetry from workload clusters
- Alloy DaemonSet through the ApplicationSet, `cluster=<name>` external label
- `telemetry.<base_domain>` ingestion with TLS + per-cluster bearer token
- Narrow workload EKS endpoints to the hub's NAT IPs

## 5. SLOs
- Sloth or Pyrra specs in Git: availability 99.5%, p95 latency < 300 ms
- Multi-window, multi-burn-rate alerts → Alertmanager → Slack/ntfy
- Error-budget dashboard

## 6. Progressive delivery
- Argo Rollouts canary 10 → 25 → 50 → 100
- AnalysisTemplate queries hub Prometheus (error rate, p99)
- Demo: push a bad tag, watch automatic rollback

## 7. Chaos and postmortems
- Chaos Mesh: pod kill, network latency, Redis outage
- A runbook for every alert (`docs/runbooks/`)
- Two blameless postmortems (`docs/postmortems/`)

## 8. Polish
- Architecture page, cost notes, demo video
