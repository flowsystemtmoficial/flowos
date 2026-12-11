const keyForAgent = (agent) => {
  const text = `${agent.name || ''} ${agent.role_description || ''}`.toLowerCase();
  if (/matr[ií]cula|onboarding|interesse/.test(text)) return 'enrollment_followup';
  if (/indicador|an[aá]lise/.test(text)) return 'indicators_analysis';
  if (/administrativ|rotina/.test(text)) return 'administrative_routine';
  if (/atendimento|triagem/.test(text)) return 'conversation_triage';
  return `business:${agent.id}`;
};

const summary = (runs) => {
  const total = runs.length;
  const completed = runs.filter((run) => run.status === 'completed').length;
  const failed = runs.filter((run) => run.status === 'failed').length;
  const skipped = runs.filter((run) => run.status === 'skipped').length;
  const latest = runs[0] || null;
  return {
    total_runs: total,
    completed_runs: completed,
    failed_runs: failed,
    skipped_runs: skipped,
    success_rate: total ? Math.round((completed / total) * 100) : null,
    last_run_at: latest?.created_at || null,
    last_status: latest?.status || null,
    recent_runs: runs.slice(0, 8).map((run) => ({
      status: run.status,
      created_at: run.created_at,
      completed_at: run.completed_at,
    })),
  };
};

export const createAgentInsightsService = ({ alignmentDb, communicationsDb }) => ({
  async list(owner) {
    const agents = (await alignmentDb.query(
      `SELECT id, name, role_description, status
       FROM aln_business_agents WHERE owner_email = $1 ORDER BY created_at DESC`,
      [owner],
    )).rows;
    if (!agents.length) return { available: true, generated_at: new Date().toISOString(), agents: [] };

    let organizationIds = [];
    try {
      organizationIds = (await alignmentDb.query(
        `SELECT organization_id FROM infra_data_connections
         WHERE owner_email = $1 AND app = 'fitflow' AND active = true`,
        [owner],
      )).rows.map((row) => row.organization_id);
    } catch {
      organizationIds = [];
    }

    if (!organizationIds.length) {
      return {
        available: false,
        generated_at: new Date().toISOString(),
        reason: 'Conecte um CT do FitFlow a esta infraestrutura para acompanhar execuções reais.',
        agents: agents.map((agent) => ({ agent_id: agent.id, agent_key: keyForAgent(agent), ...summary([]) })),
      };
    }

    const keys = [...new Set(agents.map(keyForAgent))];
    let rows = [];
    try {
      rows = (await communicationsDb.query(
        `SELECT r.agent_key, r.status, r.created_at, r.completed_at
         FROM comm_agent_runs r
         JOIN comm_channels c ON c.id = r.channel_id
         WHERE c.organization_id = ANY($1::uuid[]) AND r.agent_key = ANY($2::text[])
         ORDER BY r.created_at DESC LIMIT 400`,
        [organizationIds, keys],
      )).rows;
    } catch {
      return {
        available: false,
        generated_at: new Date().toISOString(),
        reason: 'A telemetria do FGA CONNECT ainda não está disponível.',
        agents: agents.map((agent) => ({ agent_id: agent.id, agent_key: keyForAgent(agent), ...summary([]) })),
      };
    }

    return {
      available: true,
      generated_at: new Date().toISOString(),
      agents: agents.map((agent) => {
        const agentKey = keyForAgent(agent);
        return { agent_id: agent.id, agent_key: agentKey, ...summary(rows.filter((row) => row.agent_key === agentKey)) };
      }),
    };
  },
});
