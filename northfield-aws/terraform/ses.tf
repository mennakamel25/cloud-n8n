# -----------------------------------------------------------------------------
# SES — replaces the NoOp/Set "send this manually" placeholders for client
# confirmations, missing-info requests, and rejection notices.
# -----------------------------------------------------------------------------

resource "aws_ses_email_identity" "sender" {
  email = var.ses_sender_email
}

# While your SES account is in the sandbox (default for new accounts), you can
# only send TO verified addresses. Pre-verify the case manager + any test
# recipients so the demo works before you request production access.
resource "aws_ses_email_identity" "case_manager" {
  email = var.case_manager_email
}

resource "aws_ses_email_identity" "sandbox_extra" {
  for_each = toset(var.ses_sandbox_extra_verified_emails)
  email    = each.value
}
