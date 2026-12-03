variable "project" {
  type    = string
  default = "devops-platform"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "owner" {
  description = "Owner tag value"
  type        = string
}

variable "vpc_cidr" {
  type    = string
  default = "10.20.0.0/16"
}

variable "kubernetes_version" {
  type    = string
  default = "1.31"
}

variable "node_instance_types" {
  type    = list(string)
  default = ["t3.medium"]
}

variable "node_desired_size" {
  type    = number
  default = 2
}

variable "db_instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "github_repo" {
  description = "GitHub repository allowed to assume the CI roles, as owner/name"
  type        = string
  default     = "sujit-gangarde-devops/aws-eks-devops-platform"
}

variable "alert_email" {
  description = "Email address for CloudWatch alarm notifications (leave empty to skip)"
  type        = string
  default     = ""
}

variable "domain_name" {
  description = "Optional Route 53 hosted zone (e.g. example.com). If set, ExternalDNS creates app.<domain> for the ALB."
  type        = string
  default     = ""
}

variable "night_shutdown" {
  description = "Scale the node group to 0 at night with a Lambda function (saves cost in dev)"
  type        = bool
  default     = true
}
