// Telas ligadas/desligadas por cliente e por usuário (todos os produtos).
// Guarda só o que está DESLIGADO, em duas camadas: `platform` (FGA) e `manager` (gestor do cliente).
// Em cada camada a linha do usuário substitui o padrão do cliente; o resultado é a união das duas.
// Só esconde telas no app: não é barreira de segurança da API.

export const SCREEN_ACCESS_SQL = `
CREATE TABLE IF NOT EXISTS screen_access (
  app VARCHAR(32) NOT NULL,
  org_slug VARCHAR(120) NOT NULL DEFAULT '',
  user_email VARCHAR(255) NOT NULL DEFAULT '',
  layer VARCHAR(16) NOT NULL,
  hidden TEXT[] NOT NULL DEFAULT '{}',
  updated_by VARCHAR(255),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (app, org_slug, user_email, layer)
);
`;

export const SCREEN_APPS = ['barberflow', 'grillflow', 'fitflow', 'autoflow', 'imobgrowth', 'tracker'];
const PLATFORM_ROLES = new Set(['flowos_admin', 'alinhamento_admin']);
const MANAGER_ROLES = {
  barberflow: ['barber_admin'],
  grillflow: ['grill_admin'],
  fitflow: ['fitflow_admin', 'fitflow_manager'],
  autoflow: ['autoflow_admin'],
  imobgrowth: ['imobgrowth_admin'],
  tracker: ['tracker_admin'],
};
// Telas que já nascem desligadas. Só o suporte religa, salvando o ajuste do cliente.
const DEFAULT_HIDDEN = { grillflow: ['balcao', 'delivery'] };
const APP_ALIASES = { barber: 'barberflow', guardian: 'tracker' };

const fail = (message, status = 400) => Object.assign(new Error(message), { status });
const lower = (value) => String(value ?? '').trim().toLowerCase();

export function normalizeApp(value) {
  const app = APP_ALIASES[lower(value)] ?? lower(value);
  if (!SCREEN_APPS.includes(app)) throw fail('Produto inválido.');
  return app;
}

export function normalizeHidden(input) {
  if (!Array.isArray(input) || input.length > 100) throw fail('Lista de telas inválida.');
  const keys = input.map(lower);
  if (keys.some((key) => !/^[a-z0-9_.-]{1,48}$/.test(key))) throw fail('Lista de telas inválida.');
  return [...new Set(keys)];
}

/** O que uma camada desliga para o usuário: a linha dele, senão a do cliente, senão o `fallback`. */
export function layerHidden(rows, layer, email, fallback = []) {
  const ofLayer = rows.filter((r) => r.layer === layer);
  const row = (email && ofLayer.find((r) => r.user_email === email)) || ofLayer.find((r) => r.user_email === '');
  return row?.hidden ?? fallback;
}

export function createScreenAccess({ db, fitflowOrgSlug = null }) {
  let schemaReady = false;
  async function ensureSchema() {
    if (schemaReady) return;
    await db.query(SCREEN_ACCESS_SQL);
    schemaReady = true;
  }

  /** Cargo e cliente do usuário naquele produto (login principal ou acesso extra). Sempre do banco. */
  async function identity(app, email) {
    const found = await db.query(
      'SELECT id, email, role, app, organization_slug FROM auth_users WHERE LOWER(email) = $1 AND active = true LIMIT 1',
      [lower(email)],
    );
    const user = found.rows[0];
    if (!user) return null;
    let { role, organization_slug: org } = user;
    if (!PLATFORM_ROLES.has(role) && normalizeAppSafe(user.app) !== app) {
      const extra = await db.query(
        'SELECT role, organization_slug FROM user_app_access WHERE user_id = $1 AND app = $2 LIMIT 1',
        [user.id, app],
      );
      if (extra.rows[0]) ({ role, organization_slug: org } = extra.rows[0]);
    }
    // No FitFlow a academia é a fonte da verdade: muitos logins não têm organization_slug.
    if (app === 'fitflow' && fitflowOrgSlug) org = (await fitflowOrgSlug(lower(email))) || org;
    return { email: lower(email), role, orgSlug: lower(org) };
  }

  function normalizeAppSafe(value) {
    return APP_ALIASES[lower(value)] ?? lower(value);
  }

  /** O padrão de fábrica vale só na camada da plataforma. */
  const hiddenIn = (app, rows, layer, email) =>
    layerHidden(rows, layer, email, layer === 'platform' ? DEFAULT_HIDDEN[app] : []);

  async function rowsFor(app, orgSlug) {
    const res = await db.query(
      'SELECT user_email, layer, hidden FROM screen_access WHERE app = $1 AND org_slug = $2',
      [app, orgSlug],
    );
    return res.rows;
  }

  const isManagerRole = (app, role) => MANAGER_ROLES[app].includes(role);

  /** Telas desligadas de quem está logado. */
  async function me(claims, appValue) {
    const app = normalizeApp(appValue);
    await ensureSchema();
    const who = await identity(app, claims.email);
    if (!who || PLATFORM_ROLES.has(who.role)) return { hidden: [] };
    const rows = await rowsFor(app, who.orgSlug);
    // A camada do gestor nunca vale para gestores: ninguém se tranca fora.
    const manager = isManagerRole(app, who.role) ? [] : hiddenIn(app, rows, 'manager', who.email);
    return { hidden: [...new Set([...hiddenIn(app, rows, 'platform', who.email), ...manager])] };
  }

  /** Quem está pedindo, sobre qual cliente/usuário e em qual camada pode gravar. */
  async function scope(claims, args) {
    const app = normalizeApp(args.app);
    await ensureSchema();
    const actor = await identity(app, claims.email);
    const platform = actor && PLATFORM_ROLES.has(actor.role);
    if (!platform && !(actor && isManagerRole(app, actor.role) && actor.orgSlug)) {
      throw fail('Você não pode configurar as telas.', 403);
    }
    const email = lower(args.userEmail);
    const target = email ? await identity(app, email) : null;
    if (email && !target) throw fail('Usuário não encontrado.', 404);

    let orgSlug = actor.orgSlug;
    if (platform) orgSlug = target ? target.orgSlug : lower(args.orgSlug);
    else if (target) {
      if (target.orgSlug !== actor.orgSlug) throw fail('Usuário não encontrado.', 404);
      if (PLATFORM_ROLES.has(target.role) || isManagerRole(app, target.role)) {
        throw fail('As telas de um gestor só são alteradas pelo suporte.', 403);
      }
    }
    if (!orgSlug && !email) throw fail('Informe o cliente ou o usuário.');
    return { app, orgSlug, email, layer: platform ? 'platform' : 'manager', actor };
  }

  async function getConfig(claims, args) {
    const { app, orgSlug, email, layer } = await scope(claims, args);
    const rows = await rowsFor(app, orgSlug);
    return {
      app,
      orgSlug,
      layer,
      // Existe ajuste próprio para este alvo (senão está herdando o padrão).
      custom: rows.some((r) => r.layer === layer && r.user_email === email),
      hidden: hiddenIn(app, rows, layer, email),
      // O que a outra camada já desliga: o gestor não religa; a plataforma vê o que o gestor fez.
      other: hiddenIn(app, rows, layer === 'platform' ? 'manager' : 'platform', email),
    };
  }

  /** `hidden: null` apaga o ajuste e volta a herdar o padrão. */
  async function setConfig(claims, args) {
    const { app, orgSlug, email, layer, actor } = await scope(claims, args);
    if (args.hidden === null) {
      await db.query(
        'DELETE FROM screen_access WHERE app = $1 AND org_slug = $2 AND user_email = $3 AND layer = $4',
        [app, orgSlug, email, layer],
      );
    } else {
      await db.query(
        `INSERT INTO screen_access (app, org_slug, user_email, layer, hidden, updated_by, updated_at)
         VALUES ($1, $2, $3, $4, $5, $6, NOW())
         ON CONFLICT (app, org_slug, user_email, layer)
         DO UPDATE SET hidden = EXCLUDED.hidden, updated_by = EXCLUDED.updated_by, updated_at = NOW()`,
        [app, orgSlug, email, layer, normalizeHidden(args.hidden), actor.email],
      );
    }
    return { ok: true };
  }

  return { me, getConfig, setConfig };
}
