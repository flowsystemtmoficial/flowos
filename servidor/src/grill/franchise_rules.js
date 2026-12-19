// Regras puras do Dashboard Franquia (sem banco, para poder testar).
import { roundMoney } from './driver_settlement.js';

const MODALITY_LABELS = { mesa: 'Mesa', comanda: 'Comanda', balcao: 'Balcão', delivery: 'Delivery' };

export function modalityLabel(modality) {
  const key = String(modality ?? '').trim().toLowerCase();
  if (!key) return 'Outros';
  return MODALITY_LABELS[key] || key.charAt(0).toUpperCase() + key.slice(1);
}

/**
 * Lojas que a franqueadora pode consultar: ela mesma (Matriz) e as unidades ativas.
 * units: [{ slug, name }] vindas do banco. Devolve [{ slug, name }] sem repetidos.
 */
export function allowedStores(franchisorSlug, franchisorName, units) {
  const seen = new Set([franchisorSlug]);
  const stores = [{ slug: franchisorSlug, name: franchisorName || 'Matriz' }];
  for (const u of units || []) {
    if (!u?.slug || seen.has(u.slug)) continue;
    seen.add(u.slug);
    stores.push({ slug: u.slug, name: u.name || u.slug });
  }
  return stores;
}

/**
 * Resolve o filtro de unidade pedido pelo app. O slug do cliente nunca é confiado: só vale se estiver
 * na lista permitida. Sem filtro, vale a franquia toda. Slug fora da lista lança erro.
 */
export function resolveStoreFilter(requested, stores) {
  const wanted = String(requested ?? '').trim();
  if (!wanted) return stores.map((s) => s.slug);
  if (!stores.some((s) => s.slug === wanted)) throw new Error('Unidade não pertence à franquia');
  return [wanted];
}

/** Faturamento por unidade, com participação no total. rows: [{ slug, total, count }]. */
export function summarizeUnits(stores, rows) {
  const bySlug = new Map((rows || []).map((r) => [r.slug, r]));
  const grand = stores.reduce((s, st) => s + (Number(bySlug.get(st.slug)?.total) || 0), 0);
  return stores
    .map((st) => {
      const r = bySlug.get(st.slug);
      const total = Number(r?.total) || 0;
      const count = Number(r?.count) || 0;
      return {
        slug: st.slug,
        name: st.name,
        count,
        total: roundMoney(total),
        avgTicket: count ? roundMoney(total / count) : 0,
        sharePercent: grand > 0 ? Math.round((total / grand) * 1000) / 10 : 0,
      };
    })
    .sort((a, b) => b.total - a.total || a.name.localeCompare(b.name, 'pt-BR'));
}

/**
 * Faturamento por canal. Cada venda tem o canal do pedido (telefone, iFood...) ou, sem canal, a modalidade
 * (Mesa, Comanda, Balcão). rows: [{ channel, modality, count, total }].
 */
export function groupByChannel(rows) {
  const groups = new Map();
  for (const r of rows || []) {
    const name = String(r.channel ?? '').trim() || modalityLabel(r.modality);
    const g = groups.get(name) || { channel: name, count: 0, total: 0, isChannel: !!String(r.channel ?? '').trim() };
    g.count += Number(r.count) || 0;
    g.total += Number(r.total) || 0;
    groups.set(name, g);
  }
  const grand = [...groups.values()].reduce((s, g) => s + g.total, 0);
  return [...groups.values()]
    .map((g) => ({
      channel: g.channel,
      isChannel: g.isChannel,
      count: g.count,
      total: roundMoney(g.total),
      avgTicket: g.count ? roundMoney(g.total / g.count) : 0,
      sharePercent: grand > 0 ? Math.round((g.total / grand) * 1000) / 10 : 0,
    }))
    .sort((a, b) => b.total - a.total || a.channel.localeCompare(b.channel, 'pt-BR'));
}
