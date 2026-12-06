# The few in-cluster objects that must exist before Argo CD syncs anything.
# Everything else in the cluster is owned by Argo CD (gitops/).

# Default StorageClass for Prometheus, Loki and Tempo volumes. Since EKS 1.30
# the built-in gp2 class is no longer marked default.
resource "kubernetes_storage_class_v1" "gp3" {
  metadata {
    name = "gp3"
    annotations = {
      "storageclass.kubernetes.io/is-default-class" = "true"
    }
  }

  storage_provisioner    = "ebs.csi.aws.com"
  reclaim_policy         = "Delete"
  volume_binding_mode    = "WaitForFirstConsumer"
  allow_volume_expansion = true

  parameters = {
    type      = "gp3"
    encrypted = "true"
  }

  depends_on = [aws_eks_addon.ebs_csi]
}

# Grafana's admin login. Generated here (it never appears in Git); read it
# back with the command in `terraform output grafana_admin_password_command`.
resource "random_password" "grafana_admin" {
  length  = 24
  special = false
}

resource "kubernetes_namespace_v1" "monitoring" {
  metadata {
    name = "monitoring"
  }

  # Argo CD also manages this namespace (CreateNamespace=true); don't fight it.
  lifecycle {
    ignore_changes = [metadata[0].labels, metadata[0].annotations]
  }
}

resource "kubernetes_secret_v1" "grafana_admin" {
  metadata {
    name      = "grafana-admin"
    namespace = kubernetes_namespace_v1.monitoring.metadata[0].name
  }

  data = {
    "admin-user"     = "admin"
    "admin-password" = random_password.grafana_admin.result
  }
}
