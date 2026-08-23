# Northfield Legal Aid — n8n Workflows on AWS

This is the AWS-backed version of the original 3-workflow n8n package. The mock/demo
pieces have been replaced with real infrastructure:

| Before (mock) | After (real) |
|---|---|
| Duplicate Check (hard-coded list) | RDS Postgres query against `cases` |
| Attorney Candidate Pool (hard-coded array) | RDS Postgres query against `attorneys` |
| Write Audit Log Entry (pass-through) | RDS Postgres insert into `audit_log` |
| Insert Error Log Entry (pass-through) | RDS Postgres insert into `error_log` |
| In-Memory Vector Store (RAG) | RDS Postgres + `pgvector` (`policy_chunks`) — survives restarts |
| Duplicate/Escalation/Error NoOp alerts | AWS SNS → email to Case Manager |
| Client confirmation / missing-info / rejection notices | AWS SES → real email to client |

Everything AI-related (the three Gemini agents + RAG retrieval) was already real and is unchanged.

---

## 0. What's in this package

```
terraform/   → RDS Postgres, SES identities, SNS topic, IAM user for n8n
sql/         → schema.sql (run once against the new RDS instance)
workflows/   → the 3 updated n8n workflow JSON files
```

## 1. Provision AWS infrastructure

```bash
cd terraform
terraform init
terraform apply \
  -var="ses_sender_email=you@yourdomain.com" \
  -var="case_manager_email=casemanager@yourdomain.com"
```

- `ses_sender_email` — the address n8n sends FROM. AWS emails it a verification link; click it.
- `case_manager_email` — receives SNS alerts (also gets an email to confirm the subscription) and,
  while SES is in sandbox mode, must be a *verified* address to receive anything from SES.
- Restrict `allowed_cidr_blocks` to your n8n host's IP (`/32`) once you know it — the default is
  wide open for first-run convenience only.

When it finishes, grab what you need:

```bash
terraform output db_address
terraform output db_username
terraform output -raw db_password
terraform output sns_case_manager_topic_arn
terraform output n8n_aws_access_key_id
terraform output -raw n8n_aws_secret_access_key
```

## 2. Load the database schema

```bash
cd ../sql
psql "host=$(terraform -chdir=../terraform output -raw db_address) port=5432 \
  dbname=northfield user=$(terraform -chdir=../terraform output -raw db_username) \
  password=$(terraform -chdir=../terraform output -raw db_password) sslmode=require" \
  -f schema.sql
```

This creates the `vector` extension, the `cases` / `attorneys` (pre-seeded with the 4 demo
attorneys) / `assignments` / `audit_log` / `error_log` / `policy_chunks` tables.

> `policy_chunks.embedding` is declared `vector(768)`. That only matches Gemini's output if you
> set `outputDimensionality: 768` on the Embeddings Google Gemini node's options. If you leave the
> node at its default (3072-dim), change the column to `vector(3072)` before running Workflow 1.

## 3. Add credentials in n8n

Two new credentials, in addition to the existing `Google Gemini(PaLM) Api account`:

- **Postgres** — host = `terraform output db_address`, port `5432`, database `northfield`,
  user/password from the outputs above, SSL mode `require`.
- **AWS** — access key ID / secret from `n8n_aws_access_key_id` / `n8n_aws_secret_access_key`,
  region = whatever you set for `aws_region` (default `us-east-1`).

## 4. Import the workflows and finish wiring

Import all 3 files from `workflows/` (**Workflows → Import from File**).

Each converted node has a placeholder that needs a one-time manual pick, because n8n's node UI
(topic/credential dropdowns) can't be filled from a JSON file — n8n will flag these when you open
the node:

- Every **Postgres** node → select your new Postgres credential.
- Every **AWS SES** node (`Send Client Confirmation`, `Send Missing-Info Request`,
  `Send Rejection Notice`) → select your AWS credential, and replace the `fromEmail` placeholder
  with the address you verified in step 1.
- Every **AWS SNS** node (`Duplicate Found - Notify Case Manager`, `Notify Attorney`,
  `HITL 2 - Escalate to Case Manager`, and `Alert Case Manager` in Workflow 3) → select your AWS
  credential, and replace the `topic` placeholder with `sns_case_manager_topic_arn` from Terraform.

  > Field names on the SES/SNS nodes can shift slightly between n8n versions — if a field doesn't
  > match, n8n will show it as unrecognized; just re-enter the same value (email/topic ARN) in
  > whatever the current field is called.

Then, same as before:
- Workflow 2 → ⋯ → Settings → Error Workflow → `Northfield 3 - Global Error Handler`.
- Run **Workflow 1** once (Test workflow) to populate `policy_chunks`. Re-run after any policy
  text edit, or after an RDS failover/restore.

## 5. Run Workflow 2 end-to-end

Same flow as before — sample case or real webhook POST, HITL 1 resume, urgency routing, attorney
matching, HITL 2 / SLA resume. See the node notes inside the canvas for the exact resume `curl`
commands (unchanged from the original design).

## 6. What's still a placeholder

- `Notify Attorney (SNS)` publishes to one shared topic rather than texting each attorney
  individually — add phone numbers to the `attorneys` table and swap in an SMS node once you have
  a per-attorney channel.
- SES starts in **sandbox mode** (AWS default): it can only send to verified addresses until you
  request production access in the SES console.
- `allowed_cidr_blocks` / `publicly_accessible` on RDS are demo-friendly, not production-hardened —
  put n8n and RDS in the same private VPC and turn `publicly_accessible` off for a real deployment.
