// ============================================================
// alinhamento_significado_routes.js — Triforce: Horizonte 6 · Os 3 Pilares da Vida Significativa 🏛
//   🥰 Bem-estar → Autonomia: desenhar o dia ideal, a semana ideal e a vida ideal
//   🧠 Desenvolvimento Pessoal → Competência: aprendizado contínuo contra a procrastinação
//   💼 Carreira → Legado e Pertencimento: impacto no ecossistema e carreira alinhada aos valores
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex } from './convex_emu_core.js';
import { todayStr, httpError, requireOwner } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { alinhamentoPilarQueries } from './alinhamento_pilar_routes.js';
import { tresForcas } from './alinhamento_forcas_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const BLOCOS = ['manha', 'tarde', 'noite'];

export const alinhamentoSignificadoQueries = {
  // Semana ideal (dia × bloco), dia ideal e vida ideal + comparação ideal × real por pilar (7 dias).
  'alinhamento:getSemanaIdeal': async (req) => {
    const owner = await requireOwner(req);
    const [slots, st, pilares] = await Promise.all([
      q('SELECT dow, bloco, pillar_id, atividade, minutos FROM aln_semana_ideal WHERE owner_email = $1', [owner]),
      q('SELECT dia_ideal, vida_ideal, capacidade FROM aln_user_settings WHERE owner_email = $1', [owner]),
      alinhamentoPilarQueries['alinhamento:listPilares'](req, {}),
    ]);
    const idealPorPilar = new Map();
    for (const s of slots) {
      if (!s.pillar_id) continue;
      idealPorPilar.set(s.pillar_id, (idealPorPilar.get(s.pillar_id) || 0) + (s.minutos || 0));
    }
    const comparacao = pilares.pilares.map((p) => {
      const ideal = idealPorPilar.get(p._id) || 0;
      const real = p.stats.minutosSemana || 0;
      return {
        _id: p._id,
        titulo: p.titulo,
        icone: p.icone,
        forca: p.forca || null,
        idealMin: ideal,
        realMin: real,
        pct: ideal ? Math.round((real / ideal) * 100) : null,
      };
    });
    const alertas = [...(pilares.alertas || [])];
    for (const c of comparacao) {
      if (c.idealMin && c.pct != null && c.pct < 50) {
        alertas.push(`${c.icone || '🏛️'} ${c.titulo}: só ${c.pct}% do tempo da sua semana ideal foi vivido.`);
      }
    }
    if (!slots.length) alertas.push('🥰 Desenhe sua semana ideal: é a base da autonomia — ter controle das suas ações.');
    return {
      slots: slots.map(toConvex),
      diaIdeal: st[0]?.dia_ideal || null,
      vidaIdeal: st[0]?.vida_ideal || null,
      capacidade: st[0]?.capacidade || null,
      pilares: pilares.pilares.map((p) => ({ _id: p._id, titulo: p.titulo, icone: p.icone, forca: p.forca || null })),
      comparacao,
      alertas,
    };
  },

  // Significado de um pilar: a força interna ligada a ele e o que a alimenta.
  'alinhamento:pilarSignificado': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const pilar = (await q('SELECT id, titulo, forca FROM aln_pillars WHERE id = $1 AND owner_email = $2', [args.pillarId, owner]))[0];
    if (!pilar) throw httpError('Pilar não encontrado.', 404);
    const forcas = await tresForcas(req, owner, today).catch(() => null);
    const forca = forcas?.forcas.find((f) => f.chave === pilar.forca) || null;
    const out = {
      forca: pilar.forca,
      forcaScore: forca?.score ?? null,
      forcaSequencia: forca?.sequencia ?? 0,
      recomendacao: forcas?.fraca === pilar.forca ? forcas.recomendacao : null,
    };
    if (pilar.forca === 'autonomia') {
      const slots = await q('SELECT dow, bloco, atividade, minutos FROM aln_semana_ideal WHERE owner_email = $1 AND pillar_id = $2', [owner, pilar.id]);
      const st = (await q('SELECT dia_ideal, vida_ideal FROM aln_user_settings WHERE owner_email = $1', [owner]))[0] || {};
      Object.assign(out, {
        semanaIdealMin: slots.reduce((a, s) => a + (s.minutos || 0), 0),
        semanaIdealBlocos: slots.length,
        diaIdeal: st.dia_ideal || null,
        vidaIdeal: st.vida_ideal || null,
      });
    } else if (pilar.forca === 'competencia') {
      const [skills, travadas] = await Promise.all([
        q(`SELECT id, nome, status, horas::float8 AS horas FROM aln_skills WHERE owner_email = $1 AND (pillar_id = $2 OR status = 'ativa') ORDER BY status, nome`, [
          owner,
          pilar.id,
        ]),
        q(
          `SELECT t.id, t.titulo, s.nome AS habilidade FROM aln_tasks t LEFT JOIN aln_skills s ON s.id = t.skill_id
            WHERE t.owner_email = $1 AND t.trava = 'capacidade' AND t.feita_em IS NULL AND NOT t.diaria`,
          [owner]
        ),
      ]);
      Object.assign(out, { habilidades: skills.map(toConvex), travadasCapacidade: travadas.map(toConvex) });
    } else if (pilar.forca === 'pertencimento') {
      const desde = addDaysStr(today, -89);
      const [contribs, projetos, ciclo] = await Promise.all([
        q(
          `SELECT id, descricao, tribo, dia::text AS dia FROM aln_contribuicoes
            WHERE owner_email = $1 AND (pillar_id = $2 OR pillar_id IS NULL) AND dia >= $3 ORDER BY dia DESC LIMIT 20`,
          [owner, pilar.id, desde]
        ),
        q(
          `SELECT p.id, p.titulo, p.icone, p.para_quem FROM aln_projects p LEFT JOIN aln_visions v ON v.id = p.vision_id
            WHERE p.owner_email = $1 AND p.status IN ('planejado','em_andamento') AND (v.pillar_id = $2 OR p.para_quem IS NOT NULL)`,
          [owner, pilar.id]
        ),
        q(
          `SELECT carreira_alinhada, titulo FROM aln_ciclos WHERE owner_email = $1 AND carreira_alinhada IS NOT NULL
            ORDER BY fim DESC LIMIT 1`,
          [owner]
        ),
      ]);
      const tribos = [...new Set(contribs.map((c) => c.tribo).filter(Boolean))];
      Object.assign(out, {
        contribuicoes: contribs.map(toConvex),
        tribos,
        projetosImpacto: projetos.map(toConvex),
        carreiraAlinhada: ciclo[0]?.carreira_alinhada ?? null,
        carreiraAlerta:
          ciclo[0]?.carreira_alinhada != null && ciclo[0].carreira_alinhada <= 2
            ? `💼 Na revisão do ciclo "${ciclo[0].titulo}" você deu ${ciclo[0].carreira_alinhada}/5 para o alinhamento da carreira com seus valores.`
            : null,
      });
    }
    return out;
  },
};

export const alinhamentoSignificadoMutations = {
  // Um bloco da semana ideal: { dow 0–6, bloco manha|tarde|noite, pillarId?, atividade?, minutos? } (sem pillarId e atividade = limpa).
  'alinhamento:salvarSlotIdeal': async (req, args) => {
    const owner = await requireOwner(req);
    const dow = Math.round(Number(args.dow));
    if (!(dow >= 0 && dow <= 6) || !BLOCOS.includes(args.bloco)) throw httpError('Dia ou bloco inválido.');
    const atividade = String(args.atividade ?? '').trim() || null;
    if (!args.pillarId && !atividade) {
      await q('DELETE FROM aln_semana_ideal WHERE owner_email = $1 AND dow = $2 AND bloco = $3', [owner, dow, args.bloco]);
      return { success: true };
    }
    if (args.pillarId) {
      const p = await q('SELECT id FROM aln_pillars WHERE id = $1 AND owner_email = $2', [args.pillarId, owner]);
      if (!p[0]) throw httpError('Pilar não encontrado.', 404);
    }
    const minutos = args.minutos == null || args.minutos === '' ? null : Math.max(0, Math.min(600, Math.round(Number(args.minutos))));
    await q(
      `INSERT INTO aln_semana_ideal (owner_email, dow, bloco, pillar_id, atividade, minutos) VALUES ($1,$2,$3,$4,$5,$6)
       ON CONFLICT (owner_email, dow, bloco) DO UPDATE SET pillar_id = EXCLUDED.pillar_id, atividade = EXCLUDED.atividade,
         minutos = EXCLUDED.minutos`,
      [owner, dow, args.bloco, args.pillarId || null, atividade, minutos]
    );
    return { success: true };
  },

  // Copia os blocos de um dia para outros dias (ex.: segunda → terça…sexta).
  'alinhamento:copiarDiaIdeal': async (req, args) => {
    const owner = await requireOwner(req);
    const de = Math.round(Number(args.de));
    const para = (Array.isArray(args.para) ? args.para : []).map(Number).filter((d) => d >= 0 && d <= 6 && d !== de);
    const origem = await q('SELECT bloco, pillar_id, atividade, minutos FROM aln_semana_ideal WHERE owner_email = $1 AND dow = $2', [owner, de]);
    for (const d of para) {
      await q('DELETE FROM aln_semana_ideal WHERE owner_email = $1 AND dow = $2', [owner, d]);
      for (const s of origem) {
        await q('INSERT INTO aln_semana_ideal (owner_email, dow, bloco, pillar_id, atividade, minutos) VALUES ($1,$2,$3,$4,$5,$6)', [
          owner,
          d,
          s.bloco,
          s.pillar_id,
          s.atividade,
          s.minutos,
        ]);
      }
    }
    return { success: true };
  },

  'alinhamento:salvarIdeais': async (req, args) => {
    const owner = await requireOwner(req);
    const cur = (await q('SELECT dia_ideal, vida_ideal FROM aln_user_settings WHERE owner_email = $1', [owner]))[0] || {};
    const val = (k, col) => (args[k] !== undefined ? String(args[k] ?? '').trim() || null : cur[col] ?? null);
    await q(
      `INSERT INTO aln_user_settings (owner_email, dia_ideal, vida_ideal) VALUES ($1, $2, $3)
       ON CONFLICT (owner_email) DO UPDATE SET dia_ideal = EXCLUDED.dia_ideal, vida_ideal = EXCLUDED.vida_ideal, updated_at = NOW()`,
      [owner, val('diaIdeal', 'dia_ideal'), val('vidaIdeal', 'vida_ideal')]
    );
    return { success: true };
  },
};
