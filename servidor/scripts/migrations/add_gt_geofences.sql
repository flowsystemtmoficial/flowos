-- Sentinela GPS: geofences + colunas auxiliares
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

ALTER TABLE gt_vehicles
  ADD COLUMN IF NOT EXISTS speed_limit_kmh INTEGER DEFAULT 120,
  ADD COLUMN IF NOT EXISTS history_retention_days INTEGER DEFAULT 7;

ALTER TABLE gt_clients
  ADD COLUMN IF NOT EXISTS history_retention_days INTEGER DEFAULT 7;

CREATE TABLE IF NOT EXISTS gt_geofences (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  vehicle_id UUID NOT NULL REFERENCES gt_vehicles(id) ON DELETE CASCADE,
  name VARCHAR(100) NOT NULL,
  geometry GEOMETRY(POLYGON, 4326) NOT NULL,
  active BOOLEAN DEFAULT true,
  notify_enter BOOLEAN DEFAULT true,
  notify_exit BOOLEAN DEFAULT true,
  last_state VARCHAR(20) DEFAULT 'unknown',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_gt_geofences_vehicle_id ON gt_geofences(vehicle_id);
CREATE INDEX IF NOT EXISTS idx_gt_geofences_geometry ON gt_geofences USING GIST(geometry);
