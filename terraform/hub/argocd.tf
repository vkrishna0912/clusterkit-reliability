# Bootstrap: Terraform installs Argo CD and one root Application. From then
# on Argo CD owns the hub's platform services (gitops/apps/hub).
#
# Hub settings that only Terraform knows (bucket names, zone, region) reach
# the GitOps side in one place: the root app's Helm values below.

locals {
  argocd_host  = "argocd.${var.base_domain}"
  grafana_host = "grafana.${var.base_domain}"
}

resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  namespace        = "argocd"
  create_namespace = true
  wait             = true
  timeout          = 600

  values = [yamlencode({
    global = { domain = local.argocd_host }

    configs = {
      # TLS ends at Traefik; argocd-server speaks plain HTTP behind it.
      params = { "server.insecure" = true }

      cm = {
        # Give child Applications a health status, so sync waves in the root
        # app wait for (say) cert-manager to be Healthy before the
        # ClusterIssuer that needs its CRDs. Argo CD dropped this by default in v1.8.
        "resource.customizations.health.argoproj.io_Application" = <<-LUA
          hs = {}
          hs.status = "Progressing"
          hs.message = ""
          if obj.status ~= nil and obj.status.health ~= nil then
            hs.status = obj.status.health.status
            if obj.status.health.message ~= nil then
              hs.message = obj.status.health.message
            end
          end
          return hs
        LUA
      }
    }

    server = {
      ingress = {
        enabled          = true
        ingressClassName = "traefik"
        annotations = {
          "cert-manager.io/cluster-issuer" = "letsencrypt"
        }
        tls = true
      }
    }

    dex = { enabled = false } # SSO comes later (docs/roadmap.md)

    controller = {
      resources = { requests = { cpu = "250m", memory = "512Mi" } }
    }
  })]

  depends_on = [module.eks.eks_managed_node_groups]
}

resource "helm_release" "argocd_root" {
  name       = "argocd-root"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.argocd_apps_chart_version
  namespace  = "argocd"

  values = [yamlencode({
    applications = {
      hub-root = {
        namespace  = "argocd"
        project    = "default"
        finalizers = ["resources-finalizer.argocd.argoproj.io"]

        source = {
          repoURL        = var.gitops_repo_url
          targetRevision = var.gitops_revision
          path           = "gitops/apps/hub"
          helm = {
            valuesObject = {
              gitops = {
                repoURL  = var.gitops_repo_url
                revision = var.gitops_revision
              }
              cluster = {
                name      = module.eks.cluster_name
                region    = var.region
                accountId = local.account_id
              }
              dns = {
                baseDomain    = var.base_domain
                route53ZoneId = var.route53_zone_id
                argocdHost    = local.argocd_host
                grafanaHost   = local.grafana_host
              }
              letsencrypt = {
                email   = var.letsencrypt_email
                staging = var.letsencrypt_staging
              }
              buckets = {
                loki  = aws_s3_bucket.telemetry["loki"].bucket
                tempo = aws_s3_bucket.telemetry["tempo"].bucket
              }
            }
          }
        }

        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = "argocd"
        }

        syncPolicy = {
          automated = { prune = true, selfHeal = true }
        }
      }
    }
  })]

  depends_on = [
    helm_release.argocd,
    kubernetes_storage_class_v1.gp3,
    kubernetes_secret_v1.grafana_admin,
    aws_eks_pod_identity_association.this,
  ]
}
