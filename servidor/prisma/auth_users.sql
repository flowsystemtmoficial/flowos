-- ============================================================
-- Migration: Criar tabela auth_users
-- Sistema de autenticação próprio FlowOS (substitui Firebase Auth)
--
-- Executar no banco principal (GUARDIAN_DATABASE_URL):
--   psql $GUARDIAN_DATABASE_URL -f auth_users.sql
-- ============================================================

CREATE TABLE IF NOT EXISTS auth_users (
    id                   SERIAL PRIMARY KEY,
    username             VARCHAR(255) UNIQUE,
    email                VARCHAR(255) NOT NULL UNIQUE,
    password_hash        TEXT NOT NULL,
    role                 VARCHAR(50)  NOT NULL,
    -- Qual app/produto este usuário pertence:
    -- flowos, barberflow, grillflow, tracker
    app                  VARCHAR(50)  NOT NULL DEFAULT 'flowos',
    -- Slug da organização (para multi-tenant, ex: 'restaurante-do-ze')
    organization_slug    VARCHAR(100),
    -- Refresh token armazenado (rotacionado a cada uso)
    refresh_token        TEXT,
    -- Força troca de senha no próximo login
    needs_password_change BOOLEAN NOT NULL DEFAULT true,
    -- Desativa sem deletar
    active               BOOLEAN NOT NULL DEFAULT true,
    -- Auditoria
    created_by           VARCHAR(255),
    last_login_at        TIMESTAMPTZ,
    reset_code           VARCHAR(6),
    reset_code_expires   TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Índices para queries comuns
CREATE INDEX IF NOT EXISTS idx_auth_users_username ON auth_users (username);
CREATE INDEX IF NOT EXISTS idx_auth_users_email   ON auth_users (email);
CREATE INDEX IF NOT EXISTS idx_auth_users_role    ON auth_users (role);
CREATE INDEX IF NOT EXISTS idx_auth_users_app     ON auth_users (app);

-- Trigger para atualizar updated_at automaticamente
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE 'plpgsql';

DROP TRIGGER IF EXISTS update_auth_users_updated_at ON auth_users;
CREATE TRIGGER update_auth_users_updated_at
    BEFORE UPDATE ON auth_users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ============================================================
-- Criar o primeiro usuário admin (flowos_admin)
-- IMPORTANTE: Troque a senha antes de usar em produção!
-- A senha abaixo é: flowos@2025
-- ============================================================
-- Para gerar um hash bcrypt use: node -e "const bcrypt = require('bcrypt'); bcrypt.hash('SUA_SENHA', 12).then(h => console.log(h));"

-- INSERT INTO auth_users (email, password_hash, role, app, created_by, needs_password_change)
-- VALUES (
--   'admin@flowos.com',
--   '$2b$12$HASH_GERADO_AQUI',
--   'flowos_admin',
--   'flowos',
--   'system',
--   false
-- );
