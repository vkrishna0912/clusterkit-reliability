# 0003: EKS Pod Identity for AWS access from the hub

**Status:** accepted (2026-12-06)

## Decision
Every hub component that calls AWS (EBS CSI, cert-manager, external-dns, Loki, Tempo) gets its own IAM role through an EKS Pod Identity association on a fixed namespace/service account. No IRSA annotations, no static keys.

## Why
- ClusterKit's workload clusters already use Pod Identity (Cluster Autoscaler), so both projects use one pattern.
- Associations live in Terraform next to the roles. Helm values never contain ARNs, so the GitOps side stays account-independent.
- Least privilege holds per component: cert-manager can only change `_acme-challenge` TXT records in one zone; Loki and Tempo can only reach their own bucket.

## Watch out for
The AWS SDK inside each component must support the Pod Identity credential provider. Loki, cert-manager and external-dns use SDKs that do. If Tempo's S3 client can't get credentials on first deploy, fall back to IRSA for Tempo alone and log it in problems-i-hit.md.
