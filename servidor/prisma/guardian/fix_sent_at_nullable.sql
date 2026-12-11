-- Migration: tornar sent_at nullable em gt_commands
-- Motivo: o campo deve ser NULL enquanto o comando está 'pending' e preenchido
-- apenas quando o dispositivo confirma recepção via TCP/Traccar.
-- Gerado em: 2026-08-22

ALTER TABLE gt_commands ALTER COLUMN sent_at DROP NOT NULL;
ALTER TABLE gt_commands ALTER COLUMN sent_at DROP DEFAULT;
