-- ============================================================
-- Migration: Adiciona coluna is_blocked em gt_trackers
-- Sentinela GPS — FlowOS
-- ============================================================
-- Executa com segurança (IF NOT EXISTS) para não falhar se já existir

ALTER TABLE gt_trackers
  ADD COLUMN IF NOT EXISTS is_blocked BOOLEAN NOT NULL DEFAULT FALSE;

-- Índice para facilitar queries de status de bloqueio
CREATE INDEX IF NOT EXISTS idx_gt_trackers_is_blocked
  ON gt_trackers (is_blocked)
  WHERE is_blocked = TRUE;

-- Comentário na coluna
COMMENT ON COLUMN gt_trackers.is_blocked IS
  'Indica se o motor do veículo está bloqueado via relay. '
  'Atualizado automaticamente quando o rastreador confirma o comando.';
