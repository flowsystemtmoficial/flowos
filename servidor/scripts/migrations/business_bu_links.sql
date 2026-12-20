-- Liga tarefas, metas e projetos a uma BU (infraestrutura de IA). Aditiva e idempotente.
-- Aplicar ANTES do código que lê `infrastructure_id` (infra-context.js tem fallback por texto enquanto isso).
-- Sem FK: aln_business_infrastructures usa chave composta (id, owner_email) e a coluna é só um vínculo opcional.
ALTER TABLE aln_tasks    ADD COLUMN IF NOT EXISTS infrastructure_id UUID;
ALTER TABLE aln_goals    ADD COLUMN IF NOT EXISTS infrastructure_id UUID;
ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS infrastructure_id UUID;
CREATE INDEX IF NOT EXISTS idx_aln_tasks_infra    ON aln_tasks(owner_email, infrastructure_id)    WHERE infrastructure_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_aln_goals_infra    ON aln_goals(owner_email, infrastructure_id)    WHERE infrastructure_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_aln_projects_infra ON aln_projects(owner_email, infrastructure_id) WHERE infrastructure_id IS NOT NULL;

-- Backfill das tarefas abertas pelos mesmos padrões de infraTaskPatterns (ImobGrowth e Growth Restaurante).
UPDATE aln_tasks t SET infrastructure_id = i.id
FROM aln_business_infrastructures i
WHERE t.infrastructure_id IS NULL AND i.owner_email = t.owner_email AND t.feita_em IS NULL
  AND (
    (i.system_key = 'imobgrowth' AND to_jsonb(t)::text ILIKE ANY (ARRAY['%imobgrowth%','%imob growth%','%corretorlink%']))
    OR (i.system_key = 'growth-restaurante' AND to_jsonb(t)::text ILIKE ANY (ARRAY['%chefgrowth%','%growth restaurante%','%growth-restaurante%','%#growthrestaurante%']))
  )
  AND NOT EXISTS (
    SELECT 1 FROM aln_business_infrastructures o
    WHERE o.owner_email = t.owner_email AND o.system_key IS NOT NULL AND o.id <> i.id
      AND (
        (o.system_key = 'imobgrowth' AND to_jsonb(t)::text ILIKE ANY (ARRAY['%imobgrowth%','%imob growth%','%corretorlink%']))
        OR (o.system_key = 'growth-restaurante' AND to_jsonb(t)::text ILIKE ANY (ARRAY['%chefgrowth%','%growth restaurante%','%growth-restaurante%','%#growthrestaurante%']))
      )
  ); -- tarefa que casa com as duas BUs fica sem vínculo para revisão manual
