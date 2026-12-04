variable "cluster_name" {
  type = string
}

variable "kubernetes_version" {
  type        = string
  description = "Kubernetes version selected by the environment"
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "node_sg_id" {
  type = string
}

variable "additional_sg_id" {
  type        = string
  description = "Additional SG for cluster endpoint (e.g. eks_nodes_sg)"
}

variable "api_allowed_cidrs" {
  type        = list(string)
  default     = ["0.0.0.0/0"]
  description = "CIDRs allowed to reach EKS API server public endpoint"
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

variable "tags" {
  type    = map(string)
  default = {}
}

variable "cluster_log_types" {
  type        = list(string)
  default     = []
  description = "EKS control plane log types sent to CloudWatch Logs"
}

variable "log_retention_days" {
  type        = number
  default     = 90
  description = "Retention of the EKS control plane log group"
}
