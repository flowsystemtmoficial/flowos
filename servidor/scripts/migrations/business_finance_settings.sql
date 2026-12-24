CREATE TABLE IF NOT EXISTS aln_business_finance_settings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_email VARCHAR(255) NOT NULL,
  pro_labore NUMERIC(12,2) NOT NULL DEFAULT 6000.00,
  tax_regime VARCHAR(80) NOT NULL DEFAULT 'simples_nacional',
  tax_rate NUMERIC(5,2) NOT NULL DEFAULT 6.00,
  tax_fixed_monthly NUMERIC(12,2) NOT NULL DEFAULT 0.00,
  reserve_months_target INT NOT NULL DEFAULT 6,
  reserve_monthly_contribution NUMERIC(12,2) NOT NULL DEFAULT 1500.00,
  current_reserve_balance NUMERIC(12,2) NOT NULL DEFAULT 0.00,
  custom_ticket NUMERIC(12,2) NOT NULL DEFAULT 3000.00,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (owner_email)
);
-- Percentual do lucro da empresa pago ao dono (Empresa › Financeiro).
ALTER TABLE aln_business_finance_settings ADD COLUMN IF NOT EXISTS owner_share_pct NUMERIC(5,2) NOT NULL DEFAULT 0;
