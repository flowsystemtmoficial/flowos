// Endereços web dos restaurantes (<slug>.fgaos.com.br) e se cada um responde (tela Sites do painel).
// O domínio é cadastrado um a um, sem curinga: restaurante sem domínio aparece como "sem resposta".
import { GRILL_SLUG_RE } from './web_slug.js';

const TTL = 5 * 60_000;
const TIMEOUT = 4_000;
const PARALLEL = 10;

export function createGrillSitesOverview({ grillPool, requireAdmin, ready, fetchFn = fetch }) {
  const cache = new Map();

  async function isOnline(slug) {
    const saved = cache.get(slug);
    if (saved && Date.now() - saved.at < TTL) return saved.online;
    let online = false;
    try {
      const res = await fetchFn(`https://${slug}.fgaos.com.br/`, { method: 'HEAD', signal: AbortSignal.timeout(TIMEOUT) });
      online = res.ok;
    } catch { /* sem DNS, sem certificado ou fora do ar */ }
    cache.set(slug, { online, at: Date.now() });
    return online;
  }

  async function adminSitesOverview(req) {
    await requireAdmin(req);
    await ready();
    const res = await grillPool.query('SELECT slug, name, app_name, status FROM organizations ORDER BY name');
    // Só endereço montado com slug válido: o que está no banco não escolhe para onde o servidor conecta.
    const orgs = res.rows.filter((o) => GRILL_SLUG_RE.test(o.slug || ''));
    const sites = [];
    for (let i = 0; i < orgs.length; i += PARALLEL) {
      sites.push(...await Promise.all(orgs.slice(i, i + PARALLEL).map(async (o) => ({
        slug: o.slug,
        name: o.app_name || o.name,
        status: o.status || 'active',
        url: `https://${o.slug}.fgaos.com.br`,
        online: await isOnline(o.slug),
      }))));
    }
    return sites;
  }

  return { queries: { 'grill:adminSitesOverview': adminSitesOverview } };
}
