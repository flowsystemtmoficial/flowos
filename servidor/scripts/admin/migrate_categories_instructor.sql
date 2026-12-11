-- Turmas: vínculo com instrutor e ícone personalizado
ALTER TABLE categories ADD COLUMN IF NOT EXISTS instructor_id UUID;
ALTER TABLE categories ADD COLUMN IF NOT EXISTS icon_type VARCHAR(50);
