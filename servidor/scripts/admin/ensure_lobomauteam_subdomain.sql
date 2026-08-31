-- Garante subdomínio lobomauteam para PWA por hostname.
-- Executar via fitflow_apply_sql na VPS após deploy do servidor.

UPDATE organizations
SET subdomain = 'lobomauteam'
WHERE (slug = 'lobomauteam' OR subdomain = 'lobomauteam')
  AND (subdomain IS NULL OR subdomain = '');

-- Verificação:
-- SELECT slug, subdomain, name FROM organizations WHERE slug = 'lobomauteam' OR subdomain = 'lobomauteam';
