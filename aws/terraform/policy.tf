# The least-privilege policy. Every action below is one Xplorr calls, taken
# from services/cloud-sync-service/src in the Xplorr app. All are reads.

data "aws_iam_policy_document" "read" {
  # Cost figures, and coverage and utilization for reservations and Savings Plans.
  statement {
    sid    = "CostAndCommitments"
    effect = "Allow"
    actions = [
      "ce:GetCostAndUsage",
      "ce:GetCostAndUsageWithResources",
      "ce:GetReservationCoverage",
      "ce:GetReservationUtilization",
      "ce:GetReservationPurchaseRecommendation",
      "ce:GetSavingsPlansCoverage",
      "ce:GetSavingsPlansUtilizationDetails",
      "ce:GetSavingsPlansPurchaseRecommendation",
    ]
    resources = ["*"]
  }

  # The commitments you own, which Cost Explorer does not list in full.
  statement {
    sid    = "Commitments"
    effect = "Allow"
    actions = [
      "savingsplans:DescribeSavingsPlans",
      "ec2:DescribeReservedInstances",
      "rds:DescribeReservedDBInstances",
      "elasticache:DescribeReservedCacheNodes",
    ]
    resources = ["*"]
  }

  # Credit balances and expiry dates, read automatically every day.
  statement {
    sid    = "Credits"
    effect = "Allow"
    actions = [
      "billing:GetCredits",
      "billing:GetCreditAllocationHistory",
    ]
    resources = ["*"]
  }

  # The resource inventory and network costs by VPC, NAT gateway and load
  # balancer. tag:GetResources finds resources in every service. The Lightsail
  # reads replace stale Lightsail ARNs from the tagging API with real names and
  # state.
  statement {
    sid    = "Inventory"
    effect = "Allow"
    actions = [
      "ec2:DescribeRegions",
      "ec2:DescribeInstances",
      "ec2:DescribeVolumes",
      "ec2:DescribeVpcs",
      "ec2:DescribeSubnets",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeNatGateways",
      "ec2:DescribeInternetGateways",
      "elasticloadbalancing:DescribeLoadBalancers",
      "tag:GetResources",
      "lightsail:GetInstances",
      "lightsail:GetStaticIps",
      "lightsail:GetInstanceSnapshots",
      "lightsail:GetKeyPairs",
      "lightsail:GetDisks",
      "lightsail:GetDiskSnapshots",
      "lightsail:GetLoadBalancers",
      "lightsail:GetRelationalDatabases",
    ]
    resources = ["*"]
  }

  # CPU and attachment metrics behind idle EC2 and unattached EBS findings.
  statement {
    sid       = "IdleDetection"
    effect    = "Allow"
    actions   = ["cloudwatch:GetMetricStatistics"]
    resources = ["*"]
  }

  # The Storage page and network link traffic: which S3 buckets, EFS file
  # systems, Transit Gateway attachments and VPN tunnels have metrics, and RDS
  # allocated storage. The metric values come from GetMetricStatistics above.
  statement {
    sid    = "StorageAndTraffic"
    effect = "Allow"
    actions = [
      "cloudwatch:ListMetrics",
      "rds:DescribeDBInstances",
    ]
    resources = ["*"]
  }

  # Which ECS tasks are running now, with their service, launch type and
  # capacity provider (the tagging API also returns stopped tasks), and each
  # cluster's capacity providers with their Auto Scaling groups.
  statement {
    sid    = "Containers"
    effect = "Allow"
    actions = [
      "ecs:ListTasks",
      "ecs:DescribeTasks",
      "ecs:DescribeClusters",
      "ecs:DescribeCapacityProviders",
    ]
    resources = ["*"]
  }

  # Recommendations beyond idle EC2 and unattached EBS: AWS Cost Optimization
  # Hub's own advice (rightsizing, idle, Graviton for EC2, EBS, Lambda, ECS,
  # RDS and more), CloudWatch log groups kept forever, and large S3 buckets
  # without a lifecycle rule.
  statement {
    sid    = "Recommendations"
    effect = "Allow"
    actions = [
      "cost-optimization-hub:ListRecommendations",
      "logs:DescribeLogGroups",
      "s3:GetLifecycleConfiguration",
    ]
    resources = ["*"]
  }

  # On-demand rates for sizing recommendations.
  statement {
    sid       = "Pricing"
    effect    = "Allow"
    actions   = ["pricing:GetProducts"]
    resources = ["*"]
  }

  # CloudTrail management events, for anomaly root cause analysis.
  dynamic "statement" {
    for_each = var.enable_audit_log ? [1] : []
    content {
      sid       = "AuditLog"
      effect    = "Allow"
      actions   = ["cloudtrail:LookupEvents"]
      resources = ["*"]
    }
  }

  # Optional FOCUS and carbon footprint exports in S3.
  dynamic "statement" {
    for_each = length(var.export_bucket_arns) > 0 ? [1] : []
    content {
      sid       = "ExportBucketList"
      effect    = "Allow"
      actions   = ["s3:ListBucket"]
      resources = var.export_bucket_arns
    }
  }

  dynamic "statement" {
    for_each = length(var.export_bucket_arns) > 0 ? [1] : []
    content {
      sid       = "ExportObjectRead"
      effect    = "Allow"
      actions   = ["s3:GetObject"]
      resources = [for arn in var.export_bucket_arns : "${arn}/*"]
    }
  }

  # Optional KMS keys that encrypt those exports (SSE-KMS).
  dynamic "statement" {
    for_each = length(var.export_kms_key_arns) > 0 ? [1] : []
    content {
      sid       = "ExportKmsDecrypt"
      effect    = "Allow"
      actions   = ["kms:Decrypt"]
      resources = var.export_kms_key_arns
    }
  }
}

# Read only security checks, kept apart from the cost policy so it can be
# switched off with enable_security_checks. Every action is Read or List.
data "aws_iam_policy_document" "security" {
  statement {
    sid    = "SecurityChecks"
    effect = "Allow"
    actions = [
      "securityhub:DescribeHub",
      "securityhub:GetFindings",
      "guardduty:ListDetectors",
      "guardduty:GetDetector",
      "inspector2:BatchGetAccountStatus",
      "access-analyzer:ListAnalyzers",
      "cloudtrail:DescribeTrails",
      "cloudtrail:GetTrailStatus",
      "s3:GetAccountPublicAccessBlock",
      "ec2:GetEbsEncryptionByDefault",
      "iam:GenerateCredentialReport",
      "iam:GetCredentialReport",
      "wafv2:ListWebACLs",
      "wafv2:GetWebACL",
      "wafv2:ListResourcesForWebACL",
      "wafv2:GetLoggingConfiguration",
      "bedrock:GetModelInvocationLoggingConfiguration",
    ]
    resources = ["*"]
  }
}

# What the role gets: the cost policy, plus the security checks when enabled.
data "aws_iam_policy_document" "role" {
  source_policy_documents = concat(
    [data.aws_iam_policy_document.read.json],
    var.enable_security_checks ? [data.aws_iam_policy_document.security.json] : [],
  )
}

# Who may assume the role.
data "aws_iam_policy_document" "trust" {
  statement {
    sid     = "AllowAssume"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = local.trusted_principals
    }

    dynamic "condition" {
      for_each = var.iam_external_id != "" ? [1] : []
      content {
        test     = "StringEquals"
        variable = "sts:ExternalId"
        values   = [var.iam_external_id]
      }
    }

    # xplorr_principal: only Xplorr's own onboarding roles, not every principal
    # in the Xplorr account.
    dynamic "condition" {
      for_each = local.customer_mode ? [] : [1]
      content {
        test     = "ArnLike"
        variable = "aws:PrincipalArn"
        values   = ["arn:${data.aws_partition.current.partition}:iam::${var.xplorr_account_id}:role/${var.xplorr_principal_role_pattern}"]
      }
    }
  }
}

# The only permission the customer_principal user has: assuming the Xplorr
# role here, the listed roles elsewhere, and optionally the role of the same
# name anywhere in one AWS Organization.
data "aws_iam_policy_document" "user_assume" {
  count = local.create_user ? 1 : 0

  statement {
    sid       = "AssumeXplorrRole"
    effect    = "Allow"
    actions   = ["sts:AssumeRole"]
    resources = concat([module.iam_role.arn], var.user_assumable_role_arns)
  }

  dynamic "statement" {
    for_each = var.user_assumable_org_id != "" ? [1] : []
    content {
      sid       = "AssumeXplorrRoleInOrganization"
      effect    = "Allow"
      actions   = ["sts:AssumeRole"]
      resources = ["arn:${data.aws_partition.current.partition}:iam::*:role/${var.role_name}"]

      condition {
        test     = "StringEquals"
        variable = "aws:ResourceOrgID"
        values   = [var.user_assumable_org_id]
      }
    }
  }
}
