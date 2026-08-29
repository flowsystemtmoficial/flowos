-- Colunas extras para patrocinadores (migração Convex → Postgres)
ALTER TABLE sponsors ADD COLUMN IF NOT EXISTS tv_logo_url VARCHAR(512);
ALTER TABLE sponsors ADD COLUMN IF NOT EXISTS display_order INTEGER NOT NULL DEFAULT 0;
ALTER TABLE sponsors ADD COLUMN IF NOT EXISTS show_on_fight_card BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE sponsor_plans ADD COLUMN IF NOT EXISTS display_order INTEGER NOT NULL DEFAULT 0;
