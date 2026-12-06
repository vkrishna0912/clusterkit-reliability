# EKS Pod Identity for every hub component that calls AWS. No IRSA
# annotations and no static keys: each association binds one IAM role to one
# namespace/service account, so the Helm values never mention ARNs.

data "aws_iam_policy_document" "pod_identity_trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

locals {
  zone_arn = "arn:aws:route53:::hostedzone/${var.route53_zone_id}"

  pod_identities = {
    ebs-csi = {
      namespace       = "kube-system"
      service_account = "ebs-csi-controller-sa"
      managed_policy  = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
      policy_json     = null
    }
    external-dns = {
      namespace       = "external-dns"
      service_account = "external-dns"
      managed_policy  = null
      policy_json     = data.aws_iam_policy_document.external_dns.json
    }
    cert-manager = {
      namespace       = "cert-manager"
      service_account = "cert-manager"
      managed_policy  = null
      policy_json     = data.aws_iam_policy_document.cert_manager.json
    }
    loki = {
      namespace       = "loki"
      service_account = "loki"
      managed_policy  = null
      policy_json     = data.aws_iam_policy_document.bucket["loki"].json
    }
    tempo = {
      namespace       = "tempo"
      service_account = "tempo"
      managed_policy  = null
      policy_json     = data.aws_iam_policy_document.bucket["tempo"].json
    }
  }
}

data "aws_iam_policy_document" "external_dns" {
  statement {
    actions   = ["route53:ChangeResourceRecordSets", "route53:ListResourceRecordSets", "route53:ListTagsForResources"]
    resources = [local.zone_arn]
  }
  statement {
    actions   = ["route53:ListHostedZones"]
    resources = ["*"]
  }
}

data "aws_iam_policy_document" "cert_manager" {
  statement {
    actions   = ["route53:GetChange"]
    resources = ["arn:aws:route53:::change/*"]
  }
  statement {
    actions   = ["route53:ListResourceRecordSets"]
    resources = [local.zone_arn]
  }
  # DNS-01 only ever needs TXT records under _acme-challenge.
  statement {
    actions   = ["route53:ChangeResourceRecordSets"]
    resources = [local.zone_arn]
    condition {
      test     = "ForAllValues:StringLike"
      variable = "route53:ChangeResourceRecordSetsNormalizedRecordNames"
      values   = ["_acme-challenge.*"]
    }
    condition {
      test     = "ForAllValues:StringEquals"
      variable = "route53:ChangeResourceRecordSetsRecordTypes"
      values   = ["TXT"]
    }
  }
  statement {
    actions   = ["route53:ListHostedZonesByName"]
    resources = ["*"]
  }
}

data "aws_iam_policy_document" "bucket" {
  for_each = aws_s3_bucket.telemetry

  statement {
    actions   = ["s3:ListBucket"]
    resources = [each.value.arn]
  }
  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${each.value.arn}/*"]
  }
}

resource "aws_iam_role" "pod" {
  for_each = local.pod_identities

  name               = "${local.name}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
}

resource "aws_iam_role_policy_attachment" "pod" {
  for_each = { for k, v in local.pod_identities : k => v if v.managed_policy != null }

  role       = aws_iam_role.pod[each.key].name
  policy_arn = each.value.managed_policy
}

# Filtered on managed_policy (a literal), not policy_json: policy_json depends
# on bucket ARNs, which are unknown at plan time, and for_each keys must be known.
resource "aws_iam_role_policy" "pod" {
  for_each = { for k, v in local.pod_identities : k => v if v.managed_policy == null }

  name   = each.key
  role   = aws_iam_role.pod[each.key].id
  policy = each.value.policy_json
}

resource "aws_eks_pod_identity_association" "this" {
  for_each = local.pod_identities

  cluster_name    = module.eks.cluster_name
  namespace       = each.value.namespace
  service_account = each.value.service_account
  role_arn        = aws_iam_role.pod[each.key].arn
}
