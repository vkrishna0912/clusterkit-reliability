# ClusterKit Reliability

The delivery and reliability layer for [ClusterKit](https://github.com/vkrishna0912/clusterkit).
ClusterKit provisions short-lived Kubernetes clusters. This project handles what happens after a cluster exists: getting software onto it with GitOps, watching it, defining SLOs, rolling out changes safely, and learning from failures.

```mermaid
flowchart TB
  git[Git repo<br/>apps, SLOs, dashboards]
  ck[ClusterKit<br/>provisions workload clusters]
  subgraph hub[Hub cluster: EKS, platform account]
    argo[Argo CD]
    obs[Prometheus · Loki · Tempo · Grafana]
    alert[SLO alerting]
  end
  subgraph wl[Workload cluster, created by ClusterKit]
    ro[Argo Rollouts]
    app[Sample app]
    agents[Alloy · Chaos Mesh]
  end
  git --> argo
  argo -->|deploys| wl
  ck -->|creates + registers| wl
  agents -->|push metrics, logs, traces| obs
  obs --> alert
```

**Hub and spoke.** One long-lived hub runs Argo CD and the observability stack. Workload clusters are cattle: ClusterKit creates them, its reaper deletes them, and nothing that matters lives only on them. Telemetry is pushed to the hub, so it outlives the cluster it came from. See [docs/architecture.md](docs/architecture.md) and the [decision records](docs/decisions/).

## Status

| Phase | What | Demo | Status |
|---|---|---|---|
| 1 | Hub bootstrap: EKS, Argo CD, observability stack | Grafana showing the hub's own metrics, logs and traces | **built, not yet deployed** |
| 2 | Sample app on Kubernetes: Helm chart, `/metrics`, OpenTelemetry, fault toggles | RED dashboard + a trace from frontend to Postgres | planned |
| 3 | ClusterKit integration: a cluster created in the UI registers with Argo CD | create a cluster in the UI → app deployed with no manual steps | planned |
| 4 | Telemetry from workload clusters → hub | the same dashboards, filtered by cluster | planned |
| 5 | SLOs as code, burn-rate alerts, error budgets | break the app, watch the budget burn, get paged | planned |
| 6 | Canary rollouts with automated analysis | a bad image rolls itself back | planned |
| 7 | Chaos experiments, runbooks, postmortems | a recorded game day | planned |
| 8 | Polish: docs, cost notes, demo video | | planned |

Details for each phase: [docs/roadmap.md](docs/roadmap.md).

## Repository layout

```
terraform/hub/          Hub cluster: VPC, EKS, Pod Identity roles, S3, Argo CD bootstrap
gitops/apps/hub/        App of apps (Helm chart): one Argo CD Application per platform service
gitops/values/hub/      Values for each service; Argo CD reads them straight from Git
scripts/ci/             Renders every Application the way Argo CD would, for CI
docs/                   Architecture, decisions (ADRs), roadmap, problems I hit
```

## How the hub is put together

- **Terraform does the minimum.** It creates the VPC, EKS, IAM, S3, a default gp3 StorageClass, Grafana's admin Secret, Argo CD and one root Application. Everything else in the cluster belongs to Argo CD.
- **One handoff point.** Values only Terraform knows (bucket names, hosted zone, region) go to the GitOps side through the root Application's Helm values ([argocd.tf](terraform/hub/argocd.tf)). Nothing environment-specific is committed.
- **Sync waves with real health.** Order: kube-prometheus-stack CRDs → cert-manager, external-dns, Traefik → ClusterIssuer → Loki, Tempo → Alloy. Argo CD is configured to report child Application health, so each wave waits until the previous one is actually Healthy.
- **No static AWS credentials.** cert-manager (DNS-01), external-dns, Loki, Tempo and the EBS CSI driver each get their own IAM role through EKS Pod Identity. cert-manager can only write `_acme-challenge` TXT records.
- **Every chart is pinned** in [gitops/apps/hub/values.yaml](gitops/apps/hub/values.yaml), and CI renders each one with its real values.

| Service | URL |
|---|---|
| Argo CD | `https://argocd.<base_domain>` |
| Grafana | `https://grafana.<base_domain>` (Prometheus, Loki and Tempo datasources, linked trace ↔ logs) |

## Deploy

Prerequisites: Terraform ≥ 1.9, AWS CLI, kubectl, credentials for the platform account, and ClusterKit's platform stack already applied (the hub reuses its state bucket and hosted zone).

```bash
# 0. Argo CD pulls from this repo. Public is simplest (it's a portfolio);
#    for a private repo, add a repository Secret in the argocd namespace.

cd terraform/hub
cp backend.hcl.example backend.hcl            # fill in ClusterKit's state bucket
cp terraform.tfvars.example terraform.tfvars  # domain, zone ID, email, repo URL
terraform init -backend-config=backend.hcl
terraform apply                               # ~20 min: EKS is most of it

$(terraform output -raw kubeconfig_command)
kubectl -n argocd get applications -w         # watch the waves go Healthy
```

Then:
1. `terraform output -raw argocd_admin_password_command | sh` and log in to Argo CD.
2. `terraform output -raw grafana_admin_password_command | sh` and log in to Grafana.
3. Explore → Loki → `{cluster="hub"}`. You should see logs from every hub pod.
4. When certificates are issuing correctly (`kubectl get certificate -A`), set `letsencrypt_staging = false` and apply again.

## Tear down

```bash
kubectl -n argocd delete application hub-root   # Argo CD removes the apps; the NLB and DNS records go with them
kubectl -n argocd get applications              # wait until this is empty
kubectl -n traefik get svc                      # ...and Traefik's LoadBalancer Service is gone
terraform destroy
```

Delete the root app first, while Argo CD is still running to process its finalizers. Traefik's NLB is created by the cloud controller rather than Terraform, and it would block VPC deletion (the same issue ClusterKit hit).

## Cost

Rough figures for us-east-1 running 24/7: EKS control plane ~$73/mo, NAT gateway ~$33, NLB ~$16, two Spot `*.large` nodes ~$40, EBS and S3 a few dollars. That's **about $5–6 a day**. Bring it up for demos and destroy it afterwards. HA (3 AZs, NAT per AZ, replicated Loki/Tempo) is described in [ADR 0001](docs/decisions/0001-hub-and-spoke.md) but not built.
