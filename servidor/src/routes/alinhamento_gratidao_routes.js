// ============================================================
// alinhamento_gratidao_routes.js — Triforce: Diário de Gratidão 🙏
//   Cada gratidão (pessoa, coisa, momento) se conecta aos Dias em que você agradeceu por ela.
//   Calculado: semanas, meses e anos distintos, frequência diária/semanal/mensal/anual,
//   última vez, total e status (presente → esquecida).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { todayStr, httpError, requireOwner, optionalDate, fileUrl } from './alinhamento_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const texto = (v) => String(v ?? '').trim() || null;
const DIA_MS = 86400000;
const r1 = (n) => Math.round(n * 10) / 10;
const MAX_FOTOS = 30;

// Semana ISO (segunda-feira) de um dia YYYY-MM-DD.
function semanaDe(dia) {
  const t = Date.parse(dia);
  const dow = (new Date(t).getUTCDay() + 6) % 7;
  return new Date(t - dow * DIA_MS).toISOString().slice(0, 10);
}

function statusDe(diasDesde) {
  if (diasDesde == null) return '⚪ Nova';
  if (diasDesde <= 3) return '🔥 Presente';
  if (diasDesde <= 14) return '🟢 Lembrada';
  if (diasDesde <= 45) return '🟡 Esquecendo';
  return '🔴 Esquecida';
}

// Estatísticas a partir dos dias conectados (ordenados ou não).
export function statsGratidao(dias, today = todayStr()) {
  const lista = [...new Set(dias)].sort();
  const total = lista.length;
  if (!total) {
    return {
      total: 0, semanas: 0, meses: 0, anos: 0, ultimaVez: null, primeiraVez: null, diasDesde: null,
      frequenciaDiaria: null, frequenciaSemanal: null, frequenciaMensal: null, frequenciaAnual: null, status: statusDe(null),
    };
  }
  const primeira = lista[0];
  const ultima = lista[total - 1];
  const diasPeriodo = Math.max(1, Math.round((Date.parse(today) - Date.parse(primeira)) / DIA_MS) + 1);
  const semanasPeriodo = Math.max(1, diasPeriodo / 7);
  const mesesPeriodo = Math.max(1, diasPeriodo / 30.44);
  const anosPeriodo = Math.max(1, diasPeriodo / 365.25);
  const diasDesde = Math.round((Date.parse(today) - Date.parse(ultima)) / DIA_MS);
  return {
    total,
    semanas: new Set(lista.map(semanaDe)).size,
    meses: new Set(lista.map((d) => d.slice(0, 7))).size,
    anos: new Set(lista.map((d) => d.slice(0, 4))).size,
    primeiraVez: primeira,
    ultimaVez: ultima,
    diasDesde,
    // Diária: % dos dias desde a primeira vez · demais: vezes por semana/mês/ano.
    frequenciaDiaria: Math.round((total / diasPeriodo) * 100),
    frequenciaSemanal: r1(total / semanasPeriodo),
    frequenciaMensal: r1(total / mesesPeriodo),
    frequenciaAnual: r1(total / anosPeriodo),
    status: statusDe(diasDesde),
  };
}

// Fotos por gratidão: { gratidaoId: [{ _id, url }] }, na ordem em que foram adicionadas.
export async function fotosGratidao(req, owner) {
  const rows = await q('SELECT id, gratidao_id, storage_id FROM aln_gratidao_fotos WHERE owner_email = $1 ORDER BY created_at, id', [owner]);
  const mapa = {};
  for (const f of rows) (mapa[f.gratidao_id] ||= []).push({ _id: f.id, url: fileUrl(req, f.storage_id) });
  return mapa;
}

async function listar(req, owner, id = null) {
  const itens = await q(
    `SELECT id, titulo, icone, categoria, created_at FROM aln_gratidao WHERE owner_email = $1 ${id ? 'AND id = $2' : ''}
      ORDER BY created_at`,
    id ? [owner, id] : [owner]
  );
  if (!itens.length) return [];
  const dias = await q(
    `SELECT gratidao_id, dia::text AS dia FROM aln_gratidao_dias WHERE owner_email = $1 AND gratidao_id = ANY($2::uuid[])`,
    [owner, itens.map((i) => i.id)]
  );
  const today = todayStr();
  const fotos = await fotosGratidao(req, owner);
  return itens.map((i) => ({
    _id: i.id,
    titulo: i.titulo,
    icone: i.icone,
    categoria: i.categoria,
    fotos: fotos[i.id] || [],
    ...statsGratidao(dias.filter((d) => d.gratidao_id === i.id).map((d) => d.dia), today),
  }));
}

export const alinhamentoGratidaoQueries = {
  'alinhamento:listGratidao': async (req) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const itens = await listar(req, owner);
    const todos = await q('SELECT DISTINCT dia::text AS dia FROM aln_gratidao_dias WHERE owner_email = $1', [owner]);
    const hoje = await q('SELECT gratidao_id FROM aln_gratidao_dias WHERE owner_email = $1 AND dia = $2::date', [owner, today]);
    const ordem = (s) => (s.diasDesde == null ? 9999 : s.diasDesde);
    return {
      itens: itens.sort((a, b) => b.total - a.total || ordem(a) - ordem(b)),
      hoje: hoje.map((h) => h.gratidao_id),
      // O diário como um todo (dias em que você agradeceu por algo).
      geral: statsGratidao(todos.map((d) => d.dia), today),
      // Todas as datas com gratidão (mapa "Rastro de luz" e sequência no app).
      dias: todos.map((d) => d.dia),
    };
  },

  'alinhamento:getGratidao': async (req, args) => {
    const owner = await requireOwner(req);
    const item = (await listar(req, owner, args.id))[0];
    if (!item) throw httpError('Gratidão não encontrada.', 404);
    const dias = await q(
      `SELECT dia::text AS dia, nota FROM aln_gratidao_dias WHERE owner_email = $1 AND gratidao_id = $2 ORDER BY dia DESC`,
      [owner, args.id]
    );
    return { item, dias };
  },
};

export const alinhamentoGratidaoMutations = {
  // { id?, titulo, icone?, categoria? }
  'alinhamento:salvarGratidao': async (req, args) => {
    const owner = await requireOwner(req);
    const titulo = texto(args.titulo);
    if (!titulo) throw httpError('Pelo que você é grato?');
    const vals = [titulo.slice(0, 200), texto(args.icone)?.slice(0, 16) || null, texto(args.categoria)?.slice(0, 60) || null];
    if (args.id) {
      const r = await q('UPDATE aln_gratidao SET titulo = $1, icone = $2, categoria = $3 WHERE id = $4 AND owner_email = $5 RETURNING id', [
        ...vals,
        args.id,
        owner,
      ]);
      if (!r[0]) throw httpError('Gratidão não encontrada.', 404);
      return { id: r[0].id };
    }
    const r = await q('INSERT INTO aln_gratidao (owner_email, titulo, icone, categoria) VALUES ($1, $2, $3, $4) RETURNING id', [
      owner,
      ...vals,
    ]);
    // Já conecta ao dia, se informado (ex.: criada a partir da tela do dia).
    const dia = optionalDate(args.dia, 'Dia');
    if (dia) {
      await q('INSERT INTO aln_gratidao_dias (owner_email, gratidao_id, dia) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING', [owner, r[0].id, dia]);
    }
    return { id: r[0].id };
  },

  'alinhamento:excluirGratidao': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_gratidao WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // { gratidaoId, storageId } — storageId devolvido por /api/convex_upload.
  'alinhamento:adicionarFotoGratidao': async (req, args) => {
    const owner = await requireOwner(req);
    const storageId = texto(args.storageId);
    if (!storageId || storageId.length > 255 || !/^[\w.-]+$/.test(storageId) || storageId.includes('..')) {
      throw httpError('Envie uma imagem.');
    }
    const g = await q('SELECT id FROM aln_gratidao WHERE id = $1 AND owner_email = $2', [args.gratidaoId, owner]);
    if (!g[0]) throw httpError('Gratidão não encontrada.', 404);
    const n = await q('SELECT COUNT(*)::int AS n FROM aln_gratidao_fotos WHERE gratidao_id = $1', [g[0].id]);
    if (n[0].n >= MAX_FOTOS) throw httpError(`Cada gratidão guarda até ${MAX_FOTOS} fotos.`);
    const r = await q('INSERT INTO aln_gratidao_fotos (gratidao_id, owner_email, storage_id) VALUES ($1, $2, $3) RETURNING id', [
      g[0].id,
      owner,
      storageId,
    ]);
    return { id: r[0].id };
  },

  'alinhamento:excluirFotoGratidao': async (req, args) => {
    const owner = await requireOwner(req);
    await q('DELETE FROM aln_gratidao_fotos WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },

  // Conexão gratidão ↔ dia: { gratidaoId, dia?, marcado, nota? }
  'alinhamento:marcarGratidaoDia': async (req, args) => {
    const owner = await requireOwner(req);
    const dia = optionalDate(args.dia, 'Dia') || todayStr();
    if (dia > todayStr()) throw httpError('Esse dia ainda não chegou.');
    const g = await q('SELECT id FROM aln_gratidao WHERE id = $1 AND owner_email = $2', [args.gratidaoId, owner]);
    if (!g[0]) throw httpError('Gratidão não encontrada.', 404);
    if (args.marcado === false) {
      await q('DELETE FROM aln_gratidao_dias WHERE gratidao_id = $1 AND dia = $2::date', [g[0].id, dia]);
    } else {
      await q(
        `INSERT INTO aln_gratidao_dias (owner_email, gratidao_id, dia, nota) VALUES ($1, $2, $3, $4)
         ON CONFLICT (gratidao_id, dia) DO UPDATE SET nota = COALESCE(EXCLUDED.nota, aln_gratidao_dias.nota)`,
        [owner, g[0].id, dia, texto(args.nota)]
      );
    }
    return { success: true };
  },
};
