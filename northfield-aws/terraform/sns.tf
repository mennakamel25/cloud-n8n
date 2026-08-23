# -----------------------------------------------------------------------------
# SNS — replaces the NoOp placeholders for "Duplicate Found - Notify Case
# Manager", "HITL 2 - Escalate to Case Manager", and the error-handler alert.
# -----------------------------------------------------------------------------

resource "aws_sns_topic" "case_manager_alerts" {
  name = "${local.name_prefix}-case-manager-alerts"
}

resource "aws_sns_topic_subscription" "case_manager_email" {
  topic_arn = aws_sns_topic.case_manager_alerts.arn
  protocol  = "email"
  endpoint  = var.case_manager_email
  # AWS emails var.case_manager_email a confirmation link after `apply` —
  # someone has to click it once before alerts actually arrive.
}
