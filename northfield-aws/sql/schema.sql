-- Run once against the RDS instance Terraform created, e.g.:
--   psql "host=<db_address> port=5432 dbname=northfield user=<db_username> password=<db_password> sslmode=require" -f schema.sql
--
-- Values come from `terraform output` (db_address, db_username; run
-- `terraform output -raw db_password` for the password).

CREATE EXTENSION IF NOT EXISTS vector;

-- ---------------------------------------------------------------------------
-- Core case-management tables (replaces the mock Code nodes in Workflow 2)
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS cases (
    case_id        UUID PRIMARY KEY,
    client_name    TEXT NOT NULL,
    client_email   TEXT NOT NULL,
    client_phone   TEXT,
    description    TEXT,
    stated_income  NUMERIC,
    household_size INTEGER,
    location       TEXT,
    deadline_date  DATE,
    status         TEXT DEFAULT 'intake',
    practice_area  TEXT,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_cases_email_created ON cases (lower(client_email), created_at);

CREATE TABLE IF NOT EXISTS attorneys (
    attorney_id    TEXT PRIMARY KEY,
    name           TEXT NOT NULL,
    practice_areas TEXT[] NOT NULL,
    availability   TEXT NOT NULL DEFAULT 'available', -- available | limited | unavailable
    restrictions   TEXT DEFAULT 'none'
);

INSERT INTO attorneys (attorney_id, name, practice_areas, availability, restrictions) VALUES
    ('atty_001', 'Dana Whitfield', ARRAY['Housing'], 'available', 'none'),
    ('atty_002', 'Karim Haddad',   ARRAY['Housing','Consumer Debt'], 'available', 'none'),
    ('atty_003', 'Priya Nair',     ARRAY['Family Law'], 'limited', 'no protective-order cases this month'),
    ('atty_004', 'Sam O''Connor',  ARRAY['Immigration'], 'available', 'none')
ON CONFLICT (attorney_id) DO NOTHING;

CREATE TABLE IF NOT EXISTS assignments (
    id            SERIAL PRIMARY KEY,
    case_id       UUID REFERENCES cases(case_id),
    attorney_id   TEXT REFERENCES attorneys(attorney_id),
    assigned_at   TIMESTAMPTZ,
    status        TEXT DEFAULT 'assigned'
);

CREATE TABLE IF NOT EXISTS audit_log (
    id                SERIAL PRIMARY KEY,
    case_id           UUID,
    classification    JSONB,
    policy_evidence   JSONB,
    assignment        JSONB,
    logged_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS error_log (
    id             SERIAL PRIMARY KEY,
    category       TEXT,
    failing_node   TEXT,
    error_message  TEXT,
    workflow       TEXT,
    case_id        TEXT,
    occurred_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- RAG knowledge base — replaces the In-Memory Vector Store (Workflow 1 + the
-- "Policy Vector Store (RAG Tool)" node in Workflow 2). Persists across n8n
-- restarts, unlike the original in-memory store.
--
-- IMPORTANT: vector(768) below must match the output dimensionality your
-- Embeddings Google Gemini node actually produces. gemini-embedding-001
-- defaults to 3072 dims unless you set outputDimensionality in the node's
-- options — if you leave it at default, change this to vector(3072) instead.
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS policy_chunks (
    id        SERIAL PRIMARY KEY,
    content   TEXT NOT NULL,
    metadata  JSONB,
    embedding VECTOR(768)
);

-- Build the similarity index AFTER Workflow 1 has populated the table at
-- least once (ivfflat needs data to pick good cluster centers).
-- CREATE INDEX IF NOT EXISTS idx_policy_chunks_embedding
--     ON policy_chunks USING ivfflat (embedding vector_cosine_ops) WITH (lists = 100);
