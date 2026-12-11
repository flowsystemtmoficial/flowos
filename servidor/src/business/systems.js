const invalid = (message) => { throw Object.assign(new Error(message), { statusCode: 400 }); };
const text = (value, limit) => {
  const result = String(value ?? '').trim();
  if (result.length > limit) invalid(`Texto da etapa excede ${limit} caracteres.`);
  return result;
};
const position = (value) => {
  if (value == null) return undefined;
  if (typeof value !== 'object' || !['x', 'y'].every((key) => typeof value[key] === 'number' && Number.isFinite(value[key]) && value[key] >= -10000 && value[key] <= 10000)) invalid('Posição da etapa inválida.');
  return { x: value.x, y: value.y };
};

export const validateSystemStages = (stages) => {
  if (!Array.isArray(stages) || !stages.length || stages.length > 40) invalid('Informe entre 1 e 40 etapas.');
  const ids = new Set();
  const result = stages.map((stage) => {
    if (!stage || typeof stage !== 'object') invalid('Etapa inválida.');
    const id = text(stage.id, 80);
    if (!/^[a-z][a-z0-9_-]*$/.test(id) || ids.has(id)) invalid('Identificador de etapa inválido ou duplicado.');
    ids.add(id);
    const name = text(stage.name, 160);
    if (!name) invalid('Informe o nome da etapa.');
    const target = stage.target == null ? null : Number(stage.target);
    if (target !== null && (!Number.isFinite(target) || target < 0 || target > 100)) invalid('Meta deve estar entre 0 e 100%.');
    const agent = stage.agent_id || null;
    if (agent && !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(agent)) invalid('Agente inválido.');
    if (!Array.isArray(stage.transitions) || stage.transitions.length > 8) invalid('Transições inválidas.');
    return { id, name, target, basis: text(stage.basis, 255), agent_id: agent,
      ...(stage.position == null ? {} : { position: position(stage.position) }),
      instructions: text(stage.instructions, 10000), material: text(stage.material, 10000),
      transitions: stage.transitions.map((edge) => {
        if (!edge || typeof edge !== 'object') invalid('Transição inválida.');
        return { to: text(edge.to, 80), condition: text(edge.condition, 255) };
      }) };
  });
  if (result.some((stage) => stage.transitions.some((edge) => !ids.has(edge.to) || !edge.condition))) invalid('Transição deve indicar uma etapa existente e uma condição.');
  return result;
};
