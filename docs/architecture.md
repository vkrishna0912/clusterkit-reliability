# Architecture

## Components

| Where | Component | Role |
|---|---|---|
| Hub | Argo CD | GitOps engine for the hub itself (app of apps) and, from phase 3, for every managed workload cluster (ApplicationSet with a cluster generator) |
| Hub | kube-prometheus-stack | Prometheus (remote-write receiver on), Alertmanager, Grafana, node-exporter, kube-state-metrics |
| Hub | Loki (Monolithic, S3) | Logs, `cluster` label on every stream |
| Hub | Tempo 3.x (S3) | Traces; its metrics generator writes service-graph and span metrics to Prometheus |
| Hub | Alloy | Hub's own log and trace collection |
| Hub | Traefik, cert-manager, external-dns | Ingress, Let's Encrypt certificates (DNS-01), Route 53 records |
| Workload | Argo Rollouts, sample app, Alloy, Chaos Mesh | Phases 2–7 |

## Data flows

**Delivery (phase 1 hub, phase 3 workload clusters):**
Git → Argo CD → Kubernetes API. On the hub that's in-cluster. For workload clusters (phase 3), the hub's Argo CD role assumes `clusterkit-<name>-argocd` in the customer account. That role has an EKS access entry on its one cluster.

**Telemetry (phase 4):**
Workload Alloy → `telemetry.<base_domain>` (Traefik, TLS, bearer token per cluster) → Prometheus remote write / Loki push / Tempo OTLP. Nothing on the hub pulls from workload clusters.

**Cluster lifecycle (phase 3):**
ClusterKit `runner.py`: apply → READY → register the cluster Secret with Argo CD. Destroy: deregister first (Argo CD deletes its Applications), then `terraform destroy`.

## Hub sync waves

```
-3  kube-prometheus-stack     CRDs everyone else uses (ServiceMonitor, PrometheusRule)
-2  cert-manager, external-dns, traefik
-1  ClusterIssuer (letsencrypt, Route 53 DNS-01)
 0  loki, tempo
 1  alloy
```

Argo CD's `resource.customizations.health.argoproj.io_Application` setting gives child Applications a health status. Without it, waves only order the creation of Application objects. They don't wait for the apps to become Healthy.
