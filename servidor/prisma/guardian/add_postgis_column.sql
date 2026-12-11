-- ============================================================
-- Migração SQL Manual — PostGIS em gt_history
-- Executar APÓS o prisma db push do guardian
-- ============================================================
-- 
-- O Prisma não suporta tipos GEOMETRY do PostGIS nativamente.
-- Esta migração adiciona a coluna via SQL raw e cria o índice espacial.
--
-- Executar com:
-- docker exec flowos-postgres psql -U flowos_user -d db_guardian -f /tmp/add_postgis_column.sql

-- 1. Adiciona coluna location (GEOMETRY Point, WGS84 SRID 4326)
ALTER TABLE gt_history
  ADD COLUMN IF NOT EXISTS location geometry(Point, 4326);

-- 2. Popula a coluna a partir dos campos lat/lng existentes (se houver dados)
-- UPDATE gt_history
--   SET location = ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)
--   WHERE location IS NULL AND latitude IS NOT NULL AND longitude IS NOT NULL;

-- 3. Índice espacial GIST (indispensável para bounding box e raio queries)
CREATE INDEX IF NOT EXISTS idx_gt_history_location_gist
  ON gt_history USING GIST (location);

-- 4. Índice composto para rota de veículo + tempo (já criado pelo Prisma, garantindo aqui)
CREATE INDEX IF NOT EXISTS idx_gt_history_vehicle_time
  ON gt_history (vehicle_id, timestamp DESC);

-- 5. View auxiliar para consultar lat/lng de forma legível
CREATE OR REPLACE VIEW gt_history_readable AS
SELECT
  id,
  vehicle_id,
  tracker_id,
  ST_Y(location) AS latitude,
  ST_X(location) AS longitude,
  speed,
  ignition,
  alert_type,
  timestamp,
  created_at
FROM gt_history
WHERE location IS NOT NULL;

-- 6. Função helper para inserir posição (usada pelo servidor TCP refatorado)
CREATE OR REPLACE FUNCTION insert_tracker_position(
  p_vehicle_id  UUID,
  p_tracker_id  UUID,
  p_latitude    DOUBLE PRECISION,
  p_longitude   DOUBLE PRECISION,
  p_speed       DOUBLE PRECISION,
  p_ignition    BOOLEAN,
  p_alert_type  VARCHAR DEFAULT NULL,
  p_timestamp   TIMESTAMP WITH TIME ZONE DEFAULT NOW()
) RETURNS UUID AS $$
DECLARE
  v_id UUID;
BEGIN
  INSERT INTO gt_history (
    id, vehicle_id, tracker_id, location, speed, ignition, alert_type, timestamp, created_at
  ) VALUES (
    uuid_generate_v4(),
    p_vehicle_id,
    p_tracker_id,
    ST_SetSRID(ST_MakePoint(p_longitude, p_latitude), 4326),
    p_speed,
    p_ignition,
    p_alert_type,
    COALESCE(p_timestamp, NOW()),
    NOW()
  ) RETURNING id INTO v_id;
  RETURN v_id;
END;
$$ LANGUAGE plpgsql;

-- Verificação
SELECT 
  'Coluna location adicionada com sucesso!' AS status,
  COUNT(*) AS total_registros 
FROM gt_history;

SELECT PostGIS_Full_Version() AS postgis_version;
