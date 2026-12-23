// Aviso de remapeamento: o Mapeamento de cada infra de IA vence 6 meses depois da última atualização
// de qualquer etapa. A conta da data é a mesma da tela (triforce_infra_mapping_screen.dart).
import { alinhamentoPool } from '../db_alinhamento.js';
import { isSystemWorkspaceKey } from './system-workspace.js';

const PRAZO_MESES = 6;

const json = (raw) => {
  if (typeof raw !== 'string') return raw;
  try { return JSON.parse(raw); } catch { return null; }
};

const diaBrasilia = (date) => new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Sao_Paulo' }).format(date);

/// Aceita `dd/MM/yyyy` ou ISO e devolve `yyyy-MM-dd` (ou null). Sem fuso, vale o dia escrito.
function dia(raw) {
  if (raw instanceof Date) return diaBrasilia(raw);
  const text = String(raw ?? '').trim();
  const br = /^(\d{2})\/(\d{2})\/(\d{4})$/.exec(text);
  if (br) return `${br[3]}-${br[2]}-${br[1]}`;
  if (!/^\d{4}-\d{2}-\d{2}/.test(text)) return null;
  if (!/(Z|[+-]\d{2}:?\d{2})$/.test(text)) return text.slice(0, 10);
  const date = new Date(text);
  return Number.isNaN(date.getTime()) ? null : diaBrasilia(date);
}

const maisMeses = (d, meses) => {
  const [y, m, day] = d.split('-').map(Number);
  return new Date(Date.UTC(y, m - 1 + meses, day)).toISOString().slice(0, 10);
};

/// Última atualização entre as etapas preenchidas (mercado, concorrentes, nicho em foco e persona).
function ultimoMapeamento(details, personaEm) {
  const map = json(details.market_map_json) || {};
  const temMercado = !!(map.resumo || details.description || map.tese_uma_linha || map.segmentos?.length
    || map.tendencias?.length || Object.values(map.tamanho || {}).some((s) => s?.valor || s?.conta));
  const concorrentes = json(details.competitors_map_json) || {};
  const nichos = json(details.niches_json);
  const foco = Array.isArray(nichos) ? nichos.find((n) => n?.status === 'foco') : null;
  return [
    temMercado ? map.atualizado_em : null,
    concorrentes.concorrentes?.length ? concorrentes.atualizado_em : null,
    foco?.last_mapped_at,
    personaEm,
  ].map(dia).filter(Boolean).sort().at(-1) || null;
}

/// Um lembrete por infra com mapeamento vencido. A chave muda a cada 6 meses: visto ou enviado,
/// o aviso só volta no ciclo seguinte (ou nunca, se a infra for remapeada).
export async function lembretesMapeamentoPendentes(owner, today) {
  let rows;
  try {
    rows = (await alinhamentoPool.query(
      `SELECT m.system_key, m.details, i.name,
              (SELECT MAX(p.updated_at) FROM aln_business_personas p
                WHERE p.owner_email = i.owner_email AND p.infrastructure_id = i.id AND p.status <> 'arquivada') AS persona_em
         FROM aln_business_markets m
         JOIN aln_business_infrastructures i ON i.owner_email = m.owner_email AND i.system_key = m.system_key
        WHERE m.owner_email = $1`,
      [owner]
    )).rows;
  } catch (err) {
    console.error('[Triforce Lembretes] Mapeamento:', err.message);
    return [];
  }
  const out = [];
  for (const row of rows) {
    if (!isSystemWorkspaceKey(row.system_key)) continue;
    const ultimo = ultimoMapeamento(json(row.details) || {}, row.persona_em);
    if (!ultimo) continue;
    let meses = 0;
    while (maisMeses(ultimo, meses + 1) <= today) meses++;
    if (maisMeses(ultimo, PRAZO_MESES) > today) continue;
    out.push({
      chave: `mapa:${row.system_key}:${ultimo}:${Math.max(1, Math.floor(meses / PRAZO_MESES))}`,
      tipo: 'mapeamento',
      emoji: '🗺',
      titulo: `Remapear ${row.name}`,
      texto: `Último mapeamento em ${ultimo.split('-').reverse().join('/')} (há ${Math.max(PRAZO_MESES, meses)} meses).`,
      rota: `/alinhamento/operacao/infra-ia/${row.system_key}/mapeamento`,
    });
  }
  return out;
}
