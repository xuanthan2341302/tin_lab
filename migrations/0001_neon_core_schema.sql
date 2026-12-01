-- TIN LAB Phase 1 (Cloudflare Workers + Neon PostgreSQL Free)
-- Safe, idempotent, non-destructive schema migration.
-- NEVER drops tables, NEVER truncates data, NEVER runs destructive column alterations.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Core table: student exam attempts, answers, scores, and teacher review metadata
CREATE TABLE IF NOT EXISTS exam_attempts (
  id SERIAL PRIMARY KEY,
  attempt_id UUID NOT NULL UNIQUE DEFAULT gen_random_uuid(),
  exam_id TEXT NOT NULL,
  exam_title TEXT NOT NULL,
  exam_kind TEXT NOT NULL DEFAULT 'published',
  access_code TEXT NOT NULL DEFAULT '',
  student_name TEXT NOT NULL,
  student_name_normalized TEXT NOT NULL,
  class_name TEXT NOT NULL,
  raw_class_name TEXT NOT NULL,
  started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  submitted_at TIMESTAMPTZ,
  completion_status TEXT NOT NULL DEFAULT 'in_progress'
    CHECK (completion_status IN ('in_progress', 'auto_graded', 'needs_review', 'reviewed')),
  scoring_mode TEXT NOT NULL DEFAULT 'tiered_2025',
  part1_score DOUBLE PRECISION NOT NULL DEFAULT 0,
  part1_max DOUBLE PRECISION NOT NULL DEFAULT 0,
  part2_score DOUBLE PRECISION NOT NULL DEFAULT 0,
  part2_max DOUBLE PRECISION NOT NULL DEFAULT 0,
  part3_score DOUBLE PRECISION,
  part3_max DOUBLE PRECISION NOT NULL DEFAULT 0,
  score DOUBLE PRECISION,
  max_score DOUBLE PRECISION NOT NULL DEFAULT 10,
  detailed_answers JSONB NOT NULL DEFAULT '[]'::jsonb,
  admin_feedback TEXT NOT NULL DEFAULT '',
  reviewed_by_email TEXT,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Performance indexes for 10–40+ concurrent students and Super Admin filtering/reporting
CREATE INDEX IF NOT EXISTS exam_attempts_class_name_idx
  ON exam_attempts (class_name);

CREATE INDEX IF NOT EXISTS exam_attempts_exam_id_idx
  ON exam_attempts (exam_id);

CREATE INDEX IF NOT EXISTS exam_attempts_started_at_idx
  ON exam_attempts (started_at DESC);

CREATE INDEX IF NOT EXISTS exam_attempts_completion_status_idx
  ON exam_attempts (completion_status);

CREATE INDEX IF NOT EXISTS exam_attempts_class_exam_started_idx
  ON exam_attempts (class_name, exam_id, started_at DESC);

-- 2. Governance & user directory tables (kept schema-compatible with Phase 2 / Cloud SQL)
CREATE TABLE IF NOT EXISTS role_definitions (
  role TEXT PRIMARY KEY,
  display_name TEXT NOT NULL,
  description TEXT NOT NULL,
  permissions JSONB NOT NULL DEFAULT '[]'::jsonb,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS users (
  id SERIAL PRIMARY KEY,
  uid TEXT NOT NULL UNIQUE,
  email TEXT NOT NULL,
  display_name TEXT NOT NULL DEFAULT '',
  role TEXT NOT NULL DEFAULT 'student',
  role_source TEXT NOT NULL DEFAULT 'default',
  status TEXT NOT NULL DEFAULT 'active',
  permissions JSONB NOT NULL DEFAULT '[]'::jsonb,
  email_verified BOOLEAN NOT NULL DEFAULT FALSE,
  last_login_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS admin_authorizations (
  id SERIAL PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  assigned_role TEXT NOT NULL DEFAULT 'super_admin',
  status TEXT NOT NULL DEFAULT 'pending_activation',
  is_bootstrap BOOLEAN NOT NULL DEFAULT FALSE,
  note TEXT NOT NULL DEFAULT '',
  granted_by_uid TEXT NOT NULL DEFAULT 'system',
  granted_by_email TEXT NOT NULL DEFAULT 'system',
  activated_uid TEXT,
  activated_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS admin_audit_logs (
  id SERIAL PRIMARY KEY,
  actor_uid TEXT NOT NULL,
  actor_email TEXT NOT NULL,
  action TEXT NOT NULL,
  target_email TEXT NOT NULL,
  details JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Teacher document library metadata (original files live in configured object storage)
CREATE TABLE IF NOT EXISTS teacher_documents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_uid TEXT NOT NULL REFERENCES users(uid) ON DELETE CASCADE,
  original_filename TEXT NOT NULL,
  file_extension TEXT NOT NULL,
  mime_type TEXT NOT NULL,
  file_size_bytes INTEGER NOT NULL,
  sha256 TEXT NOT NULL,
  storage_provider TEXT NOT NULL,
  storage_bucket TEXT NOT NULL,
  storage_key TEXT NOT NULL,
  drive_file_id TEXT,
  drive_folder_key TEXT DEFAULT '01_TAI_LIEU_GOC',
  drive_folder_id TEXT,
  drive_folder_path TEXT,
  drive_web_view_link TEXT,
  drive_verified_at TIMESTAMPTZ,
  drive_owner_email TEXT,
  processing_status TEXT NOT NULL DEFAULT 'Uploaded',
  status_note TEXT NOT NULL DEFAULT '',
  ai_agent_hook JSONB NOT NULL DEFAULT '{}'::jsonb,
  last_status_updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS teacher_documents_owner_created_idx
  ON teacher_documents (owner_uid, created_at DESC);

CREATE INDEX IF NOT EXISTS teacher_documents_sha256_idx
  ON teacher_documents (owner_uid, sha256);

-- 4. Google Drive folder mapping per administrator account
CREATE TABLE IF NOT EXISTS google_drive_folders (
  id SERIAL PRIMARY KEY,
  owner_email TEXT NOT NULL,
  folder_key TEXT NOT NULL,
  folder_name TEXT NOT NULL,
  drive_folder_id TEXT NOT NULL,
  parent_drive_folder_id TEXT,
  folder_path TEXT NOT NULL,
  web_view_link TEXT,
  verified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT google_drive_folders_owner_key_unique UNIQUE (owner_email, folder_key)
);

-- 5. AI extraction drafts; questions are retained as JSONB for review before approval
CREATE TABLE IF NOT EXISTS question_import_drafts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_uid TEXT NOT NULL REFERENCES users(uid) ON DELETE CASCADE,
  title TEXT NOT NULL,
  bank_name TEXT NOT NULL DEFAULT '',
  document_category TEXT NOT NULL DEFAULT 'question_document',
  answer_provision_mode TEXT NOT NULL DEFAULT 'embedded_in_file',
  source_document_name TEXT NOT NULL,
  source_format TEXT NOT NULL,
  source_file_hash TEXT NOT NULL,
  answer_file_name TEXT,
  library_document_id UUID,
  status TEXT NOT NULL DEFAULT 'draft',
  document_analysis JSONB,
  questions JSONB NOT NULL DEFAULT '[]'::jsonb,
  warnings JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS question_import_drafts_owner_updated_idx
  ON question_import_drafts (owner_uid, updated_at DESC);

-- 6. Legacy allowlist retained for compatibility with existing admin code
CREATE TABLE IF NOT EXISTS teacher_allowlist (
  id SERIAL PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  note TEXT NOT NULL DEFAULT '',
  granted_by_uid TEXT NOT NULL DEFAULT 'system',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
