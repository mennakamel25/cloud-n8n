variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix used on all created resources"
  type        = string
  default     = "northfield"
}

variable "environment" {
  description = "Environment tag (dev/staging/prod)"
  type        = string
  default     = "dev"
}

variable "db_name" {
  description = "Postgres database name"
  type        = string
  default     = "northfield"
}

variable "db_username" {
  description = "Master username for RDS"
  type        = string
  default     = "northfield_admin"
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t4g.micro"
}

variable "db_engine_version" {
  description = "Postgres engine version. Must be >= 15.2 for the pgvector extension to be available on RDS."
  type        = string
  default     = "16.4"
}

variable "db_allocated_storage" {
  description = "Storage in GB for RDS"
  type        = number
  default     = 20
}

variable "publicly_accessible" {
  description = "Whether RDS gets a public endpoint. Set false and add a VPN/bastion/EC2-hosted n8n for production."
  type        = bool
  default     = true
}

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed to reach Postgres on 5432 (e.g. your n8n host's IP as /32). Do NOT leave this as 0.0.0.0/0 outside a throwaway demo."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "ses_sender_email" {
  description = "Email address n8n will send client/attorney notifications FROM. Must be verified in SES (Terraform creates the identity, but YOU must click the verification link AWS emails you)."
  type        = string
}

variable "case_manager_email" {
  description = "Email address that receives SNS alerts (duplicate case found, SLA escalation, workflow errors). Also gets a subscription-confirmation email you must click."
  type        = string
}

variable "ses_sandbox_extra_verified_emails" {
  description = "Optional extra recipient emails to pre-verify while SES is still in sandbox mode (sandbox SES can only send to verified addresses)."
  type        = list(string)
  default     = []
}
