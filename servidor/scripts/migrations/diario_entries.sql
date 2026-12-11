-- ============================================================
-- Migration: diario_entries.sql
-- Tabela para o diário digital intimista (estilo "Diário de uma Paixão")
-- ============================================================

CREATE TABLE IF NOT EXISTS entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title VARCHAR(255),
  content TEXT NOT NULL,
  publish_date DATE NOT NULL DEFAULT CURRENT_DATE,
  status VARCHAR(20) NOT NULL DEFAULT 'published', -- 'draft' | 'published'
  read_at TIMESTAMPTZ,
  liked BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_entries_publish_date ON entries (publish_date);
CREATE INDEX IF NOT EXISTS idx_entries_status ON entries (status);

