// Design System das aplicações (Triforce › Infraestruturas de IA › Marca).
// Fica em ecosystem_configs.design_system, na linha da infra. Mantenha as listas iguais às de
// frontend/lib/core/theme/design_tokens.dart.

export const DESIGN_ECOSYSTEMS = ['imobgrowth', 'growth_restaurante', 'fightgrowth', 'autogrowth'];
const APPS = ['app', 'pdv'];
const COLORS = ['primary', 'secondary', 'background', 'surface', 'border', 'text', 'textMuted', 'success', 'warning', 'danger'];
const RADII = ['button', 'input', 'card'];
const FONTS = ['Inter', 'Montserrat', 'Poppins', 'Roboto', 'Manrope', 'Outfit', 'DM Sans', 'Plus Jakarta Sans',
  'Space Grotesk', 'Nunito', 'Work Sans', 'Sora'];
const MAX_LENGTH = 20000;

function invalid(message) {
  const err = new Error(message);
  err.statusCode = 400;
  return err;
}

const isObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);

/** Reconstrói um conjunto de tokens só com o que é conhecido e está preenchido. */
function cleanTokens(input, where) {
  const out = {};
  if (!isObject(input)) return out;

  if (input.mode) {
    if (input.mode !== 'dark' && input.mode !== 'light') throw invalid(`${where}: modo deve ser "dark" ou "light".`);
    out.mode = input.mode;
  }

  const colors = {};
  for (const key of COLORS) {
    const hex = String(input.colors?.[key] ?? '').trim().replace(/^#/, '').toUpperCase();
    if (!hex) continue;
    if (!/^[0-9A-F]{6}$/.test(hex)) throw invalid(`${where}: cor "${key}" precisa ser um hex de 6 dígitos.`);
    colors[key] = hex;
  }
  if (Object.keys(colors).length) out.colors = colors;

  const fonts = {};
  for (const key of ['heading', 'body']) {
    const font = String(input.fonts?.[key] ?? '').trim();
    if (!font) continue;
    if (!FONTS.includes(font)) throw invalid(`${where}: fonte "${font}" não está na lista.`);
    fonts[key] = font;
  }
  if (Object.keys(fonts).length) out.fonts = fonts;

  const radius = {};
  for (const key of RADII) {
    const raw = input.radius?.[key];
    if (raw === undefined || raw === null || raw === '') continue;
    const value = Number(raw);
    if (!Number.isInteger(value) || value < 0 || value > 32) throw invalid(`${where}: canto "${key}" vai de 0 a 32.`);
    radius[key] = value;
  }
  if (Object.keys(radius).length) out.radius = radius;

  return out;
}

/** Valida o que veio do Triforce. Devolve o JSON a gravar, ou null quando não há nada preenchido. */
export function serializeDesignSystem(input) {
  if (input === null || input === undefined) return null;
  if (!isObject(input)) throw invalid('Design System inválido.');

  const base = cleanTokens(input.base, 'Base');
  const apps = {};
  for (const key of APPS) {
    const tokens = cleanTokens(input.apps?.[key], key.toUpperCase());
    if (Object.keys(tokens).length) apps[key] = tokens;
  }
  if (!Object.keys(base).length && !Object.keys(apps).length) return null;

  const json = JSON.stringify({ version: 1, base, apps });
  if (json.length > MAX_LENGTH) throw invalid('Design System grande demais.');
  return json;
}

export function parseDesignSystem(raw) {
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch {
    return null;
  }
}
