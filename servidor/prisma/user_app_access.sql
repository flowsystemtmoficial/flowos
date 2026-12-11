-- ============================================================
-- Migration: Criar tabela user_app_access
-- Permite que um usuário tenha acesso a múltiplos produtos/apps
--
-- Executar no banco principal (GUARDIAN_DATABASE_URL):
--   psql $GUARDIAN_DATABASE_URL -f user_app_access.sql
-- ============================================================

CREATE TABLE IF NOT EXISTS user_app_access (
  id                SERIAL PRIMARY KEY,
  user_id           INTEGER NOT NULL REFERENCES auth_users(id) ON DELETE CASCADE,
  app               VARCHAR(50) NOT NULL,
  role              VARCHAR(50) NOT NULL,
  organization_slug VARCHAR(100),
  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(user_id, app)
);

CREATE INDEX IF NOT EXISTS idx_user_app_access_user_id ON user_app_access (user_id);
CREATE INDEX IF NOT EXISTS idx_user_app_access_app     ON user_app_access (app);
