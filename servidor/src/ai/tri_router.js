// Saneamento puro do roteador do TRI (sem rede), para ser testável.
// O app envia, por fluxo, os campos que aceita pré-preenchidos (fields).
// A IA só pode devolver chaves dessa lista; o resto é descartado.

const MAX_TEXTO = 300;

export function sanitizarFluxos(flows = []) {
  return (Array.isArray(flows) ? flows : []).slice(0, 80).map((flow) => ({
    id: String(flow?.id || '').slice(0, 80),
    title: String(flow?.title || '').slice(0, 120),
    description: String(flow?.description || '').slice(0, 240),
    fields: (Array.isArray(flow?.fields) ? flow.fields : []).slice(0, 12).map((f) => ({
      key: String(f?.key || '').slice(0, 40),
      type: f?.type === 'number' ? 'number' : f?.type === 'choice' ? 'choice' : 'text',
      options: Array.isArray(f?.options) ? f.options.slice(0, 30).map((o) => String(o).slice(0, 60)) : undefined,
    })).filter((f) => f.key),
  })).filter((flow) => flow.id && flow.title);
}

export function sanitizarContexto(ctx = {}) {
  const route = String(ctx?.route || '').slice(0, 200);
  const history = (Array.isArray(ctx?.history) ? ctx.history : []).slice(-4).map((m) => ({
    from: m?.from === 'bot' ? 'bot' : 'user',
    text: String(m?.text || '').slice(0, 300),
  })).filter((m) => m.text);
  return { route, history };
}

/** Mantém só chaves permitidas, com o tipo certo. Retorna objeto simples. */
export function sanitizarPreset(preset, flow) {
  const out = {};
  if (!preset || typeof preset !== 'object' || !flow) return out;
  for (const f of flow.fields || []) {
    if (!Object.prototype.hasOwnProperty.call(preset, f.key)) continue;
    const raw = preset[f.key];
    if (raw === null || raw === undefined || raw === '') continue;
    if (f.type === 'number') {
      const n = typeof raw === 'number' ? raw : Number(String(raw).replace(',', '.'));
      if (Number.isFinite(n) && n >= 0 && n < 1e12) out[f.key] = n;
    } else if (f.type === 'choice') {
      const v = String(raw);
      if ((f.options || []).includes(v)) out[f.key] = v;
    } else {
      const v = String(raw).trim().slice(0, MAX_TEXTO);
      if (v) out[f.key] = v;
    }
  }
  return out;
}
