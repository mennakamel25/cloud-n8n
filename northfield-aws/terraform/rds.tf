# -----------------------------------------------------------------------------
# RDS PostgreSQL — replaces the mock Code nodes (Duplicate Check, Attorney Pool,
# Audit Log, Error Log) AND the in-memory RAG vector store (via the pgvector
# extension), so everything survives an n8n restart.
# -----------------------------------------------------------------------------

resource "random_password" "db_password" {
  length      = 24
  special     = false # keeps it safe to drop straight into connection strings/JSON
  min_upper   = 2
  min_lower   = 2
  min_numeric = 2
}

resource "aws_db_subnet_group" "this" {
  name       = "${local.name_prefix}-db-subnets"
  subnet_ids = data.aws_subnets.default.ids
}

resource "aws_security_group" "db" {
  name        = "${local.name_prefix}-db-sg"
  description = "Allow Postgres access to the Northfield RDS instance"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Postgres from allowed CIDRs"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Postgres 15.2+ ships the pgvector extension; no custom parameter group is
# required — it's enabled per-database with `CREATE EXTENSION vector;`
# (see ../sql/schema.sql, run once after the instance is up).
resource "aws_db_instance" "northfield" {
  identifier     = "${local.name_prefix}-pg"
  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db_password.result
  port     = 5432

  allocated_storage     = var.db_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true
  db_subnet_group_name  = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = var.publicly_accessible

  backup_retention_period = 7
  deletion_protection     = false # flip to true once this is a real production system
  skip_final_snapshot     = true  # flip to false + set final_snapshot_identifier for prod
  apply_immediately       = true
}

resource "aws_secretsmanager_secret" "db" {
  name = "${local.name_prefix}-pg-credentials"
}

resource "aws_secretsmanager_secret_version" "db" {
  secret_id = aws_secretsmanager_secret.db.id
  secret_string = jsonencode({
    host     = aws_db_instance.northfield.address
    port     = aws_db_instance.northfield.port
    dbname   = var.db_name
    username = var.db_username
    password = random_password.db_password.result
  })
}
