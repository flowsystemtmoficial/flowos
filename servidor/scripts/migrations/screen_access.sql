-- Telas ligadas/desligadas (banco global). Aditivo; espelha SCREEN_ACCESS_SQL em src/screens/screen_access.js.
CREATE TABLE IF NOT EXISTS screen_access (
  app VARCHAR(32) NOT NULL,
  org_slug VARCHAR(120) NOT NULL DEFAULT '',
  user_email VARCHAR(255) NOT NULL DEFAULT '',
  layer VARCHAR(16) NOT NULL,
  hidden TEXT[] NOT NULL DEFAULT '{}',
  updated_by VARCHAR(255),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (app, org_slug, user_email, layer)
);
