variable "aws_region" {
  type    = string
  default = "ap-northeast-1"
}

variable "aws_profile" {
  type        = string
  description = "Local AWS CLI profile for the infrastructure account"
}

variable "cluster_name" {
  type    = string
  default = "x509-authentik"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "allowed_cidrs" {
  type        = list(string)
  default     = ["0.0.0.0/0"]
  description = "Client CIDRs enforced by nginx for HTTPS and, for the SSH demo, by the VPC NACL (RADIUS access is configured separately)"

  validation {
    condition     = length(var.allowed_cidrs) <= 70
    error_message = "At most 70 CIDRs fit within the SSH demo NACL rule numbers 10-89."
  }
}

variable "ebs_reclaim_policy" {
  type        = string
  default     = "Retain"
  description = "gp3 StorageClass reclaim policy: Retain keeps EBS volumes after PVC deletion (production), Delete removes them (demo)"

  validation {
    condition     = contains(["Retain", "Delete"], var.ebs_reclaim_policy)
    error_message = "ebs_reclaim_policy must be Retain or Delete."
  }
}

variable "ssh_demo_enabled" {
  type        = bool
  default     = false
  description = "Expose the RADIUS-authenticated SSH demo device on NLB TCP 22"
}

variable "radius_image_tag" {
  type        = string
  default     = ""
  description = "Tag of a locally built RADIUS outpost image in this project's ECR repository; empty uses the upstream image"
}

variable "observability_enabled" {
  type        = bool
  default     = true
  description = "CloudWatch Container Insights, application logs (Fluent Bit) and EKS control plane logs"
}

variable "cluster_log_types" {
  type        = list(string)
  default     = ["api", "audit", "authenticator"]
  description = "EKS control plane log types sent to CloudWatch Logs"
}

variable "log_retention_days" {
  type        = number
  default     = 90
  description = "Retention of the EKS and Container Insights log groups"
}

variable "radius_public_enabled" {
  type        = bool
  default     = false
  description = "Create the NLB UDP 1812 listener and target group (not bound to the RADIUS Service yet)"
}

variable "api_allowed_cidrs" {
  type        = list(string)
  default     = ["0.0.0.0/0"]
  description = "CIDRs allowed to reach EKS API server (add operator IPs here)"
}

variable "kubernetes_version" {
  type    = string
  default = "1.37"
}

variable "node_capacity_type" {
  type        = string
  default     = "ON_DEMAND"
  description = "EKS node capacity type: ON_DEMAND (default; PostgreSQL EBS is AZ-bound) or SPOT"
  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.node_capacity_type)
    error_message = "node_capacity_type must be ON_DEMAND or SPOT."
  }
}

variable "node_instance_types" {
  type        = list(string)
  default     = ["t4g.large"]
  description = "Graviton ARM64 instance types (list several for Spot availability fallback)"
}

variable "desired_nodes" {
  type    = number
  default = 2
}

variable "min_nodes" {
  type    = number
  default = 1
}

variable "max_nodes" {
  type    = number
  default = 4
}

variable "authentik_domain" {
  type        = string
  description = "FQDN for Authentik, e.g. auth.example.org"
}

variable "authentik_bootstrap_email" {
  type        = string
  description = "Email address for the initial akadmin account"
}

variable "authentik_bootstrap_password" {
  type        = string
  sensitive   = true
  description = "Password for the initial akadmin account (set by operator)"
}

variable "acme_email" {
  type        = string
  description = "ACME account contact email"
}

variable "acme_server" {
  type        = string
  default     = "https://acme-v02.api.letsencrypt.org/directory"
  description = "Use the Let's Encrypt staging directory for initial HTTP01 tests"
}

variable "s3_archive_bucket" {
  type        = string
  default     = ""
  description = "Existing S3 bucket that receives a copy of application logs, resource metrics and EKS audit logs (empty: off)"
}

variable "s3_archive_prefix" {
  type        = string
  default     = "x509-authentik"
  description = "Folder (key prefix) in s3_archive_bucket"
}
