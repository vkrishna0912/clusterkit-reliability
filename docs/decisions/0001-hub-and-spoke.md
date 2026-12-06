# 0001: Hub and spoke, hub in the platform account

**Status:** accepted (2026-12-06)

## Context
ClusterKit creates workload clusters with a TTL and destroys them when it runs out. Anything that only lives on a workload cluster (deploy tooling, dashboards, logs) dies with it.

## Decision
- One long-lived **hub** EKS cluster runs Argo CD and the observability stack. Workload clusters only run workloads and lightweight agents.
- The hub lives in the **same AWS account as ClusterKit's control plane** (659788917271, us-east-1). That means one place to operate, and it reuses ClusterKit's state bucket and Route 53 zone.
- Demo-sized: 2 AZs, one NAT gateway, Spot nodes, single-replica Loki/Tempo/Prometheus.

## Consequences
- The hub is a single point of failure for deploys and observability, but not for running workloads: workload clusters keep serving if the hub is down.
- A separate tooling account would give a smaller blast radius and a cleaner IAM story, at the cost of more cross-account plumbing. Worth doing in production; for a portfolio, the same account is enough.

## What production would change
3 AZs and a NAT gateway per AZ; Argo CD in HA mode; Mimir or Amazon Managed Prometheus instead of single Prometheus; Loki/Tempo in distributed mode; a separate tooling account; Argo CD and Grafana behind SSO only.
