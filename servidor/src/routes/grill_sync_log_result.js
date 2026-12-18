// result_json é JSONB: o driver `pg` entrega objeto, não string.
// Aceita os dois formatos para não quebrar o reenvio de mutações já aplicadas.
export function parseLoggedResult(value) {
  if (value == null) return {};
  if (typeof value !== 'string') return value;
  try {
    return JSON.parse(value);
  } catch {
    return {};
  }
}
