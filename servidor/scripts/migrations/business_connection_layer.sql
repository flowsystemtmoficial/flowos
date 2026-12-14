-- Camada própria do encaixe: permite conectar um módulo de qualquer camada do banco a uma camada da infra.
-- Vazio = segue a camada do módulo. Aditiva e idempotente: compatível com o código anterior.
ALTER TABLE aln_business_connections ADD COLUMN IF NOT EXISTS layer VARCHAR(30) NOT NULL DEFAULT '';
