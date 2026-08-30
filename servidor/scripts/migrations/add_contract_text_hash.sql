-- Migration: contract text hash for Sentinela GPS electronic signature audit
ALTER TABLE gt_clients
  ADD COLUMN IF NOT EXISTS contract_text_hash VARCHAR(64);
