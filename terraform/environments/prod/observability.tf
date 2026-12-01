# CloudWatch observability (AWS only; kind is unaffected).
# - Container Insights: node/Pod CPU, memory, network and restarts.
# - Fluent Bit: every container's stdout/stderr, including Authentik server/worker,
#   the RADIUS outpost and ssh-demo, to /aws/containerinsights/<cluster>/application.
# AWS API calls are already recorded by the organization CloudTrail trail.

locals {
  container_insights_log_groups = var.observability_enabled ? toset(["application", "dataplane", "host", "performance"]) : toset([])
}

# Created up front so the add-on writes to groups with a retention period.
resource "aws_cloudwatch_log_group" "container_insights" {
  for_each          = local.container_insights_log_groups
  name              = "/aws/containerinsights/${var.cluster_name}/${each.key}"
  retention_in_days = var.log_retention_days
  tags              = local.common_tags
}

data "aws_iam_policy_document" "cloudwatch_agent_assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_id}:sub"
      # The add-on's CloudWatch agent and Fluent Bit share this service account.
      values = ["system:serviceaccount:amazon-cloudwatch:cloudwatch-agent"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_id}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "cloudwatch_agent" {
  count              = var.observability_enabled ? 1 : 0
  name               = "${var.cluster_name}-cloudwatch-agent"
  assume_role_policy = data.aws_iam_policy_document.cloudwatch_agent_assume.json
  tags               = local.common_tags
}

resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  count      = var.observability_enabled ? 1 : 0
  role       = aws_iam_role.cloudwatch_agent[0].name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_eks_addon" "cloudwatch_observability" {
  count                    = var.observability_enabled ? 1 : 0
  cluster_name             = module.eks.cluster_name
  addon_name               = "amazon-cloudwatch-observability"
  service_account_role_arn = aws_iam_role.cloudwatch_agent[0].arn
  depends_on = [
    module.eks,
    aws_iam_role_policy_attachment.cloudwatch_agent,
    aws_cloudwatch_log_group.container_insights,
  ]
}

# Copy logs and resource metrics to an existing S3 bucket under s3_archive_prefix,
# continuously via CloudWatch Logs subscription filters and Kinesis Data Firehose.
# Firehose unpacks the CloudWatch Logs envelopes, so objects hold one event per line (gzip).
locals {
  s3_archive_enabled    = var.observability_enabled && var.s3_archive_bucket != ""
  s3_archive_bucket_arn = "arn:aws:s3:::${var.s3_archive_bucket}"
  s3_archive_sources = local.s3_archive_enabled ? {
    application = "/aws/containerinsights/${var.cluster_name}/application" # Authentik, RADIUS, ssh-demo, nginx
    performance = "/aws/containerinsights/${var.cluster_name}/performance" # node/Pod resource metrics
    eks-audit   = "/aws/eks/${var.cluster_name}/cluster"                   # EKS API/audit/authenticator
  } : {}
}

data "aws_iam_policy_document" "firehose_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["firehose.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "log_archive_firehose" {
  count              = local.s3_archive_enabled ? 1 : 0
  name               = "${var.cluster_name}-log-archive-firehose"
  assume_role_policy = data.aws_iam_policy_document.firehose_assume.json
  tags               = local.common_tags
}

resource "aws_iam_role_policy" "log_archive_firehose" {
  count = local.s3_archive_enabled ? 1 : 0
  name  = "write-${replace(var.s3_archive_prefix, "/", "-")}"
  role  = aws_iam_role.log_archive_firehose[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetBucketLocation", "s3:ListBucket", "s3:ListBucketMultipartUploads"]
        Resource = local.s3_archive_bucket_arn
      },
      {
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:AbortMultipartUpload"]
        Resource = "${local.s3_archive_bucket_arn}/${var.s3_archive_prefix}/*"
      },
    ]
  })
}

resource "aws_kinesis_firehose_delivery_stream" "log_archive" {
  for_each    = local.s3_archive_sources
  name        = "${var.cluster_name}-${each.key}-to-s3"
  destination = "extended_s3"
  tags        = local.common_tags

  extended_s3_configuration {
    role_arn            = aws_iam_role.log_archive_firehose[0].arn
    bucket_arn          = local.s3_archive_bucket_arn
    prefix              = "${var.s3_archive_prefix}/${each.key}/"
    error_output_prefix = "${var.s3_archive_prefix}/errors/${each.key}/"
    buffering_interval  = 300
    buffering_size      = 5
    compression_format  = "GZIP"

    processing_configuration {
      enabled = true
      processors {
        type = "Decompression"
        parameters {
          parameter_name  = "CompressionFormat"
          parameter_value = "GZIP"
        }
      }
      processors {
        type = "CloudWatchLogProcessing"
        parameters {
          parameter_name  = "DataMessageExtraction"
          parameter_value = "true"
        }
      }
    }
  }

  depends_on = [aws_iam_role_policy.log_archive_firehose]
}

data "aws_iam_policy_document" "logs_to_firehose_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["logs.${var.aws_region}.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "logs_to_firehose" {
  count              = local.s3_archive_enabled ? 1 : 0
  name               = "${var.cluster_name}-logs-to-firehose"
  assume_role_policy = data.aws_iam_policy_document.logs_to_firehose_assume.json
  tags               = local.common_tags
}

resource "aws_iam_role_policy" "logs_to_firehose" {
  count = local.s3_archive_enabled ? 1 : 0
  name  = "put-records"
  role  = aws_iam_role.logs_to_firehose[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["firehose:PutRecord", "firehose:PutRecordBatch"]
      Resource = [for s in aws_kinesis_firehose_delivery_stream.log_archive : s.arn]
    }]
  })
}

resource "aws_cloudwatch_log_subscription_filter" "log_archive" {
  for_each        = local.s3_archive_sources
  name            = "to-s3-${var.s3_archive_prefix}"
  log_group_name  = each.value
  filter_pattern  = ""
  destination_arn = aws_kinesis_firehose_delivery_stream.log_archive[each.key].arn
  role_arn        = aws_iam_role.logs_to_firehose[0].arn

  depends_on = [
    module.eks,
    aws_cloudwatch_log_group.container_insights,
    aws_iam_role_policy.logs_to_firehose,
  ]
}
