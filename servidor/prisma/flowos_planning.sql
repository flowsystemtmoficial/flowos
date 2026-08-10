-- ============================================================
-- Migration: Criar tabela flowos_planning
-- Armazena o estado global (JSON) do planejamento FGA
--
-- Executar no banco principal (GUARDIAN_DATABASE_URL):
--   psql $GUARDIAN_DATABASE_URL -f flowos_planning.sql
-- ============================================================

CREATE TABLE IF NOT EXISTS flowos_planning (
    id SERIAL PRIMARY KEY,
    state_data JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Inserir o registro único inicial se a tabela estiver vazia
INSERT INTO flowos_planning (id, state_data)
SELECT 1, '{"items": [], "purpose": "", "vision": "", "pillars": ""}'::jsonb
WHERE NOT EXISTS (SELECT 1 FROM flowos_planning WHERE id = 1);
