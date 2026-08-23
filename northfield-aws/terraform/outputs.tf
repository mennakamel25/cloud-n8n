output "db_endpoint" {
  description = "Host:port for the Postgres credential in n8n"
  value       = aws_db_instance.northfield.endpoint
}

output "db_address" {
  value = aws_db_instance.northfield.address
}

output "db_name" {
  value = var.db_name
}

output "db_username" {
  value = var.db_username
}

output "db_password" {
  value     = random_password.db_password.result
  sensitive = true
}

output "db_secret_arn" {
  description = "Secrets Manager ARN holding host/port/db/user/password as JSON"
  value       = aws_secretsmanager_secret.db.arn
}

output "sns_case_manager_topic_arn" {
  description = "Paste this into the AWS SNS nodes in Workflow 2 and 3 (Topic ARN field)"
  value       = aws_sns_topic.case_manager_alerts.arn
}

output "ses_sender_identity" {
  value = aws_ses_email_identity.sender.email
}

output "n8n_aws_access_key_id" {
  value = aws_iam_access_key.n8n_app.id
}

output "n8n_aws_secret_access_key" {
  value     = aws_iam_access_key.n8n_app.secret
  sensitive = true
}
