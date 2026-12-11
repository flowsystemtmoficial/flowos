const STATE_RANK = { vazia: 0, incompleta: 1, configurando: 2, operante: 3 };

/**
 * Prontidão de uma infraestrutura a partir das conexões (já unidas aos módulos).
 * Conexões pausadas não entregam nem exigem capacidades.
 * Estados: vazia → incompleta (faltam capacidades) → configurando → operante.
 */
export const infraReadiness = (connections = []) => {
  const live = connections.filter((c) => c.status !== 'pausada');
  const provided = new Set(live.flatMap((c) => c.provides ?? []));
  const openNeeds = [...new Set(live.flatMap((c) => c.needs ?? []))].filter((need) => !provided.has(need)).sort();
  const active = live.filter((c) => c.status === 'ativa').length;
  let state = 'operante';
  if (!connections.length || !live.length) state = 'vazia';
  else if (openNeeds.length) state = 'incompleta';
  else if (active < live.length) state = 'configurando';
  return {
    state,
    rank: STATE_RANK[state],
    provides: [...provided].sort(),
    open_needs: openNeeds,
    active_count: active,
    total_count: connections.length,
  };
};
