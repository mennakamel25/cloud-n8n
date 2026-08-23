# -----------------------------------------------------------------------------
# IAM — a scoped-down programmatic user for n8n's AWS credential (SES + SNS
# nodes). RDS access is via the Postgres credential (host/user/password from
# Secrets Manager), not IAM, so it isn't included in this policy.
# -----------------------------------------------------------------------------

resource "aws_iam_user" "n8n_app" {
  name = "${local.name_prefix}-n8n-app-user"
}

resource "aws_iam_access_key" "n8n_app" {
  user = aws_iam_user.n8n_app.name
}

data "aws_iam_policy_document" "n8n_app" {
  statement {
    sid    = "SendEmail"
    effect = "Allow"
    actions = [
      "ses:SendEmail",
      "ses:SendRawEmail",
    ]
    resources = ["*"]
  }

  statement {
    sid       = "PublishAlerts"
    effect    = "Allow"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.case_manager_alerts.arn]
  }

  statement {
    sid       = "ReadDbSecret"
    effect    = "Allow"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_secretsmanager_secret.db.arn]
  }
}

resource "aws_iam_user_policy" "n8n_app" {
  name   = "${local.name_prefix}-n8n-app-policy"
  user   = aws_iam_user.n8n_app.name
  policy = data.aws_iam_policy_document.n8n_app.json
}
