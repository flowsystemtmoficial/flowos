// ============================================================
// alinhamento_config_routes.js — Triforce: ⚙️ Configurações + 🔔 Lembretes
//   Todos os limites e fórmulas do sistema (alvo de execução, limites de foco, blocos, ritmo das metas,
//   pesos da priorização, tempo de revisão) ficam ajustáveis por usuário em aln_config.dados (JSONB).
//   Lembretes: calculados na hora (in-app) e enviados por e-mail (Resend, o mesmo do Sentinela GPS)
//   por um job a cada 15 min — cada lembrete sai no máximo 1× por período (aln_lembretes_log).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { requireOwner, todayStr, fileUrl } from './alinhamento_routes.js';
import { addDaysStr } from './alinhamento_identidade_routes.js';
import { sequencias } from './alinhamento_tipos_meta_routes.js';
import { sendEmail } from '../email.js';
import { gerarCodigo, statusVinculo, desvincular } from '../telegram_financeiro_webhook.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);
const qs = (sql, params) => q(sql, params).catch(() => []);

// tipo: int | pct | bool | hora | dia (0 = domingo … 6 = sábado)
export const CONFIG_GRUPOS = [
  {
    chave: 'execucao', emoji: '🏃', titulo: 'Execução',
    campos: [
      { chave: 'alvoExecucao', titulo: 'Alvo de execução semanal', tipo: 'pct', padrao: 85, min: 50, max: 100,
        info: 'Percentual das tarefas planejadas na semana que precisam ser feitas (12 Semanas, maestria e alertas).' },
      { chave: 'metaBatalhasSemana', titulo: 'Batalhas por semana (performance 100%)', tipo: 'int', padrao: 15, min: 1, max: 100,
        info: 'Quantas batalhas concluídas em 7 dias valem 100% no indicador de Performance da Zona de Ação.' },
      { chave: 'blocoCentralMin', titulo: 'Bloco da tarefa central (min)', tipo: 'int', padrao: 90, min: 15, max: 480,
        info: 'Duração padrão do bloco protegido da tarefa central da semana.' },
      { chave: 'blocoPadraoMin', titulo: 'Bloco padrão (min)', tipo: 'int', padrao: 60, min: 15, max: 480,
        info: 'Duração padrão dos demais blocos agendados no Planejamento Semanal.' },
      { chave: 'adiarDias', titulo: 'Renegociar urgência (+ dias)', tipo: 'int', padrao: 7, min: 1, max: 60,
        info: 'Quantos dias uma urgência renegociada é empurrada quando você não escolhe a data.' },
    ],
  },
  {
    chave: 'foco', emoji: '🎯', titulo: 'Limites de foco',
    campos: [
      { chave: 'maxVitaisSemana', titulo: 'Tarefas vitais por semana', tipo: 'int', padrao: 5, min: 1, max: 15,
        info: 'Máximo de tarefas vitais escolhidas no Planejamento Semanal.' },
      { chave: 'maxProjetosTrimestre', titulo: 'Projetos por trimestre', tipo: 'int', padrao: 6, min: 1, max: 20,
        info: 'Acima disso o Planejamento Trimestral sugere adiar projetos.' },
      { chave: 'maxFocoSemana', titulo: 'Projetos em foco por semana', tipo: 'int', padrao: 3, min: 1, max: 10,
        info: 'Capacidade semanal: o trimestre tem 12 × este número de “semanas de foco”.' },
      { chave: 'minMetasAnuais', titulo: 'Mínimo de metas anuais', tipo: 'int', padrao: 10, min: 1, max: 50,
        info: 'Abaixo disso o Planner de Metas avisa que o ano está pouco diversificado.' },
      { chave: 'maxMetasAnuais', titulo: 'Máximo de metas anuais', tipo: 'int', padrao: 15, min: 1, max: 50,
        info: 'Acima disso o Planner de Metas avisa que o foco está diluído.' },
    ],
  },
  {
    chave: 'ritmo', emoji: '📈', titulo: 'Ritmo das metas',
    campos: [
      { chave: 'ritmoAdiantado', titulo: '🟢 Adiantado a partir de (% do esperado)', tipo: 'pct', padrao: 105, min: 100, max: 200,
        info: 'Valor atual ≥ esperado × este % → Adiantado.' },
      { chave: 'ritmoNoRitmo', titulo: '🟡 No ritmo a partir de (% do esperado)', tipo: 'pct', padrao: 90, min: 10, max: 100,
        info: 'Entre este % e o de Adiantado → No ritmo; abaixo → Atrasado.' },
    ],
  },
  {
    chave: 'priorizacao', emoji: '⚖️', titulo: 'Pesos da priorização',
    campos: [
      { chave: 'pesoAlinhamento', titulo: '🧭 Alinhamento', tipo: 'int', padrao: 25, min: 0, max: 50, info: 'Serve a uma meta, plano ou batalha em foco?' },
      { chave: 'pesoEisenhower', titulo: '🚨 Urgência × Importância', tipo: 'int', padrao: 25, min: 0, max: 50, info: 'Quadrante de Eisenhower.' },
      { chave: 'pesoImpacto', titulo: '🎯 Impacto 80/20', tipo: 'int', padrao: 20, min: 0, max: 50, info: 'É dos 20% que geram 80% do resultado?' },
      { chave: 'pesoEnergia', titulo: '⚡ Energia & capacidade', tipo: 'int', padrao: 15, min: 0, max: 50, info: 'Combina com sua energia agora?' },
      { chave: 'pesoResistencia', titulo: '🐸 Resistência', tipo: 'int', padrao: 15, min: 0, max: 50, info: 'É o sapo que você vem adiando?' },
    ],
  },
  {
    chave: 'revisao', emoji: '🔁', titulo: 'Tempo recomendado de revisão (min)',
    campos: [
      { chave: 'revDiaMin', titulo: '📒 Diário', tipo: 'int', padrao: 10, min: 1, max: 120, info: 'Fechamento do dia.' },
      { chave: 'revSemanaMin', titulo: '🗓 Semanal', tipo: 'int', padrao: 150, min: 10, max: 600, info: 'Revisão + planejamento da semana.' },
      { chave: 'revMesMin', titulo: '📅 Mensal', tipo: 'int', padrao: 240, min: 10, max: 900, info: 'KPIs, rotina, metas e identidade.' },
      { chave: 'revTrimestreMin', titulo: '🎯 Trimestral', tipo: 'int', padrao: 150, min: 10, max: 900, info: 'Planos de ação das 12 semanas.' },
      { chave: 'revAnoMin', titulo: '🧭 Anual', tipo: 'int', padrao: 900, min: 30, max: 3000, info: 'A revisão mais profunda.' },
    ],
  },
  {
    chave: 'lembretes', emoji: '🔔', titulo: 'Lembretes',
    campos: [
      { chave: 'lembretesApp', titulo: 'Mostrar lembretes no app', tipo: 'bool', padrao: true, info: 'Cartão de lembretes no topo da Zona de Ação.' },
      { chave: 'lembretesEmail', titulo: 'Enviar lembretes por e-mail', tipo: 'bool', padrao: true, info: 'Enviados para o e-mail da sua conta, no máximo 1× por período.' },
      { chave: 'horaFecharDia', titulo: 'Fechar o dia a partir de', tipo: 'hora', padrao: '21:00', info: 'Se o dia ainda não foi fechado (passo 6).' },
      { chave: 'horaSequencia', titulo: 'Avisar sequência em risco a partir de', tipo: 'hora', padrao: '19:00', info: 'Hábitos com sequência ≥ 2 ainda não marcados hoje.' },
      { chave: 'diaRevisaoSemanal', titulo: 'Dia da revisão semanal', tipo: 'dia', padrao: 0, info: 'Dia em que a revisão da semana é cobrada.' },
      { chave: 'horaRevisaoSemanal', titulo: 'Hora da revisão semanal', tipo: 'hora', padrao: '18:00', info: 'A partir desta hora, no dia escolhido.' },
      { chave: 'avisoFimCicloDias', titulo: 'Avisar fim de mês/trimestre/ano (dias antes)', tipo: 'int', padrao: 3, min: 0, max: 15,
        info: 'Lembra a revisão do ciclo nos últimos N dias (e no 1º dia do ciclo seguinte se ficou para trás).' },
    ],
  },
];

const CAMPOS = CONFIG_GRUPOS.flatMap((g) => g.campos);
export const CONFIG_PADRAO = Object.fromEntries(CAMPOS.map((c) => [c.chave, c.padrao]));

function normalizar(c, v) {
  if (v === undefined || v === null || v === '') return c.padrao;
  switch (c.tipo) {
    case 'bool':
      return v === true || v === 'true';
    case 'hora':
      return /^([01]\d|2[0-3]):[0-5]\d$/.test(String(v)) ? String(v) : c.padrao;
    case 'dia': {
      const n = Math.round(Number(v));
      return Number.isFinite(n) && n >= 0 && n <= 6 ? n : c.padrao;
    }
    default: {
      const n = Math.round(Number(v));
      if (!Number.isFinite(n)) return c.padrao;
      return Math.max(c.min ?? -Infinity, Math.min(c.max ?? Infinity, n));
    }
  }
}

const schemaReady = (async () => {
  try {
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_config (
        owner_email VARCHAR(255) PRIMARY KEY,
        dados JSONB NOT NULL DEFAULT '{}'::jsonb,
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      -- Foto de perfil (aparece no chat do Tri e nas Configurações).
      ALTER TABLE aln_config ADD COLUMN IF NOT EXISTS foto_storage_id VARCHAR(255);
      CREATE TABLE IF NOT EXISTS aln_lembretes_log (
        owner_email VARCHAR(255) NOT NULL,
        chave VARCHAR(80) NOT NULL,
        enviado_em TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, chave)
      );
      CREATE TABLE IF NOT EXISTS aln_lembretes_vistos (
        owner_email VARCHAR(255) NOT NULL,
        chave VARCHAR(255) NOT NULL,
        visto_em TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, chave)
      );
    `);
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar Configurações:', err.message);
  }
})();

// Cache em memória (60 s) — a configuração é lida por várias telas a cada requisição.
const cache = new Map();
const TTL = 60 * 1000;

export async function getConfig(owner) {
  const c = cache.get(owner);
  if (c && Date.now() - c.t < TTL) return c.v;
  await schemaReady;
  const r = await qs('SELECT dados FROM aln_config WHERE owner_email = $1', [owner]);
  const dados = r[0]?.dados || {};
  const v = Object.fromEntries(CAMPOS.map((f) => [f.chave, normalizar(f, dados[f.chave])]));
  cache.set(owner, { v, t: Date.now() });
  return v;
}

// ── Lembretes ───────────────────────────────────────────────
function agoraBrasilia() {
  const p = Object.fromEntries(
    new Intl.DateTimeFormat('en-GB', { timeZone: 'America/Sao_Paulo', hour: '2-digit', minute: '2-digit', weekday: 'short', hour12: false })
      .formatToParts(new Date())
      .map((x) => [x.type, x.value])
  );
  const dias = { Sun: 0, Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6 };
  return { hora: `${p.hour === '24' ? '00' : p.hour}:${p.minute}`, diaSemana: dias[p.weekday] ?? 0 };
}

const segunda = (d) => addDaysStr(d, -((new Date(`${d}T12:00:00Z`).getUTCDay() + 6) % 7));
const fimDoMes = (d) => {
  const [y, m] = d.split('-').map(Number);
  return new Date(Date.UTC(y, m, 0)).toISOString().slice(0, 10);
};
const diasEntre = (a, b) => Math.round((Date.parse(`${b}T12:00:00Z`) - Date.parse(`${a}T12:00:00Z`)) / 86400000);

/// Lembretes pendentes agora para o usuário. Cada um: { chave (única no período), tipo, emoji, titulo, texto, rota }.
export async function lembretesPendentes(owner, cfg) {
  const today = todayStr();
  const { hora, diaSemana } = agoraBrasilia();
  const seg = segunda(today);
  const mes = `${today.slice(0, 7)}-01`;
  const ano = Number(today.slice(0, 4));
  const out = [];
  const [fech, exec, sem, revMes, revAno, ciclos, habs] = await Promise.all([
    qs('SELECT 1 FROM aln_fechamentos WHERE owner_email = $1 AND dia = $2::date', [owner, today]),
    qs('SELECT passos FROM aln_execucao_dia WHERE owner_email = $1 AND dia = $2::date', [owner, today]),
    qs('SELECT concluida_em FROM aln_semanas WHERE owner_email = $1 AND inicio = $2::date', [owner, seg]),
    qs('SELECT revisado_em, mes::text AS mes FROM aln_revisoes_mes WHERE owner_email = $1 AND mes >= ($2::date - INTERVAL \'1 month\')', [owner, mes]),
    qs('SELECT ano FROM aln_revisoes_ano WHERE owner_email = $1 AND ano >= $2', [owner, ano - 1]),
    qs(
      `SELECT id, titulo, inicio::text AS inicio, fim::text AS fim, (revisao IS NOT NULL OR analise_performance IS NOT NULL) AS revisado
         FROM aln_ciclos WHERE owner_email = $1 AND fim >= ($2::date - 3) AND inicio <= $2::date`,
      [owner, today]
    ),
    hora >= cfg.horaSequencia
      ? qs(
          `SELECT t.id, t.titulo, t.dias_fixos,
                  ARRAY(SELECT c.dia::text FROM aln_task_checkins c WHERE c.task_id = t.id AND c.dia >= ($2::date - 400)) AS dias
             FROM aln_tasks t WHERE t.owner_email = $1 AND t.diaria AND t.ativo IS NOT FALSE`,
          [owner, today]
        )
      : [],
  ]);

  // 1 · Fechar o dia (passo 6 da Zona de Ação).
  const passos = exec[0]?.passos || [];
  if (hora >= cfg.horaFecharDia && !fech.length && !passos.includes('vitorias')) {
    out.push({ chave: `dia:${today}`, tipo: 'dia', emoji: '🌙', titulo: 'Feche o seu dia',
      texto: 'Registre vitórias, aprendizados e o plano de amanhã (passo 6 · ~10 min).', rota: '/alinhamento/acao' });
  }
  // 2 · Sequência em risco.
  for (const h of habs) {
    const fixos = new Set(String(h.dias_fixos || '').split(',').filter(Boolean).map(Number));
    const s = sequencias(new Set(h.dias || []), fixos, today);
    if (s.emRisco && s.atual >= 2) {
      out.push({ chave: `seq:${h.id}:${today}`, tipo: 'sequencia', emoji: '🔥', titulo: `Sequência em risco: ${h.titulo}`,
        texto: `${s.atual} dia(s) seguidos — marque hoje para não quebrar.`, rota: '/alinhamento/acao' });
    }
  }
  // 3 · Revisão semanal (no dia escolhido e nos dias seguintes até a semana ser concluída).
  const diasDesde = (diaSemana - cfg.diaRevisaoSemanal + 7) % 7;
  const passouDoDia = diasDesde > 0 || hora >= cfg.horaRevisaoSemanal;
  const semanaRevisada = !!sem[0]?.concluida_em;
  if (passouDoDia && !semanaRevisada && diasDesde <= 2) {
    out.push({ chave: `semana:${seg}`, tipo: 'semana', emoji: '🗓', titulo: 'Revisão semanal',
      texto: `Revise a semana e planeje a próxima (~${Math.round(cfg.revSemanaMin / 60 * 10) / 10} h).`, rota: `/alinhamento/semanas/${seg}` });
  }
  // 4 · Fim do mês (últimos N dias) ou mês anterior sem revisão (primeiros 3 dias).
  const fm = fimDoMes(today);
  const revisados = new Set(revMes.filter((r) => r.revisado_em).map((r) => r.mes.slice(0, 7)));
  if (diasEntre(today, fm) < cfg.avisoFimCicloDias && !revisados.has(today.slice(0, 7))) {
    out.push({ chave: `mes:${today.slice(0, 7)}`, tipo: 'mes', emoji: '📅', titulo: 'Revisão do mês',
      texto: `O mês termina em ${diasEntre(today, fm) + 1} dia(s): KPIs, metas e foco do próximo mês.`, rota: `/alinhamento/revisao` });
  } else if (Number(today.slice(8)) <= 3) {
    const ant = addDaysStr(mes, -1).slice(0, 7);
    if (!revisados.has(ant)) {
      out.push({ chave: `mes:${ant}`, tipo: 'mes', emoji: '📅', titulo: 'Revisão do mês passado pendente',
        texto: 'Feche o mês anterior antes de seguir: KPIs, lições e foco.', rota: `/alinhamento/revisao` });
    }
  }
  // 5 · Fim do trimestre (ciclo de 12 semanas).
  for (const c of ciclos) {
    const falta = diasEntre(today, c.fim);
    if (!c.revisado && falta < cfg.avisoFimCicloDias && falta >= -3) {
      out.push({ chave: `tri:${c.id}`, tipo: 'trimestre', emoji: '🎯', titulo: `Revisão do trimestre: ${c.titulo}`,
        texto: falta >= 0 ? `Faltam ${falta + 1} dia(s) para o fim do ciclo.` : 'O ciclo terminou e ainda não foi revisado.',
        rota: '/alinhamento/trimestre/revisao' });
    }
  }
  // 6 · Fim do ano.
  const revAnos = new Set(revAno.map((r) => Number(r.ano)));
  const fa = `${ano}-12-31`;
  if (diasEntre(today, fa) < Math.max(cfg.avisoFimCicloDias, 15) && !revAnos.has(ano)) {
    out.push({ chave: `ano:${ano}`, tipo: 'ano', emoji: '🧭', titulo: `Revisão anual ${ano}`,
      texto: 'Reserve algumas horas: evolução, metas, identidade e o plano do próximo ano.', rota: `/alinhamento/anos/${ano}` });
  } else if (today.slice(5) <= '01-07' && !revAnos.has(ano - 1)) {
    out.push({ chave: `ano:${ano - 1}`, tipo: 'ano', emoji: '🧭', titulo: `Revisão anual ${ano - 1} pendente`,
      texto: 'Feche o ano anterior antes de planejar este.', rota: `/alinhamento/anos/${ano - 1}` });
  }
  const { lembretesCapsulas } = await import('./alinhamento_capsulas_routes.js');
  out.push(...await lembretesCapsulas(owner));
  const { novosVideosYoutubePendentes } = await import('./cerebro_conhecimento_routes.js');
  out.push(...await novosVideosYoutubePendentes(owner));
  const { lembretesIptvPendentes } = await import('./alinhamento_business_routes.js');
  out.push(...await lembretesIptvPendentes(owner));
  const { lembretesMapeamentoPendentes } = await import('../business/mapping-review.js');
  out.push(...await lembretesMapeamentoPendentes(owner, today));
  const vistosRows = await qs('SELECT chave FROM aln_lembretes_vistos WHERE owner_email = $1', [owner]);
  const vistosSet = new Set(vistosRows.map((r) => r.chave));
  return out.filter((item) => !vistosSet.has(item.chave));
}

const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);

function emailHtml(itens) {
  const lis = itens
    .map((l) => `<div style="padding:12px 14px;margin:8px 0;border:1px solid #2a2f3a;border-radius:10px;background:#12141b;">
        <div style="font-weight:700;color:#fff;">${l.emoji} ${esc(l.titulo)}</div>
        <div style="color:#9ca3af;margin-top:4px;">${esc(l.texto)}</div></div>`)
    .join('');
  return `<div style="font-family:sans-serif;max-width:560px;margin:0 auto;padding:24px;border:1px solid #1f2937;border-radius:12px;background:#0b0c10;color:#e5e7eb;">
      <h2 style="margin:0 0 4px;color:#a78bfa;">🔱 Triforce · Lembretes</h2>
      <div style="color:#9ca3af;margin-bottom:12px;">O que está esperando por você agora:</div>
      ${lis}
      <div style="color:#6b7280;font-size:12px;margin-top:18px;">Ajuste horários ou desligue em ⚙️ Configurações → Lembretes.</div>
    </div>`;
}

const EMAIL_OK = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

/// Job: a cada 15 min envia por e-mail os lembretes ainda não enviados no período.
export async function runAlinhamentoLembretes() {
  await schemaReady;
  if (!process.env.RESEND_API_KEY) return { sent: 0, scanned: 0 };
  const owners = await qs(
    `SELECT owner_email FROM aln_onboarding UNION SELECT owner_email FROM aln_config`,
    []
  );
  let sent = 0;
  for (const { owner_email: owner } of owners) {
    if (!EMAIL_OK.test(owner || '')) continue;
    try {
      const cfg = await getConfig(owner);
      if (!cfg.lembretesEmail) continue;
      const pend = await lembretesPendentes(owner, cfg);
      if (!pend.length) continue;
      const ja = new Set((await qs('SELECT chave FROM aln_lembretes_log WHERE owner_email = $1 AND chave = ANY($2::text[])', [owner, pend.map((p) => p.chave)])).map((r) => r.chave));
      const novos = pend.filter((p) => !ja.has(p.chave));
      if (!novos.length) continue;
      await sendEmail({
        to: owner,
        subject: novos.length === 1 ? `🔱 ${novos[0].titulo}` : `🔱 Triforce: ${novos.length} lembretes`,
        html: emailHtml(novos),
        text: novos.map((l) => `${l.emoji} ${l.titulo}\n${l.texto}`).join('\n\n'),
      });
      await q(
        `INSERT INTO aln_lembretes_log (owner_email, chave) SELECT $1, unnest($2::text[]) ON CONFLICT DO NOTHING`,
        [owner, novos.map((p) => p.chave)]
      );
      sent += novos.length;
    } catch (err) {
      console.error(`[Triforce Lembretes] Falha para ${owner}:`, err.message);
    }
  }
  await qs(`DELETE FROM aln_lembretes_log WHERE enviado_em < NOW() - INTERVAL '400 days'`, []);
  return { sent, scanned: owners.length };
}

export const alinhamentoConfigQueries = {
  'alinhamento:configuracoes': async (req) => {
    const owner = await requireOwner(req);
    const cfg = await getConfig(owner);
    const foto = (await qs('SELECT foto_storage_id FROM aln_config WHERE owner_email = $1', [owner]))[0]?.foto_storage_id;
    return {
      fotoUrl: fileUrl(req, foto),
      valores: cfg,
      padrao: CONFIG_PADRAO,
      grupos: CONFIG_GRUPOS,
      email: owner,
      emailAtivo: !!process.env.RESEND_API_KEY,
    };
  },
  // Bot do Telegram para lançar saídas financeiras.
  'alinhamento:telegramStatus': async (req) => statusVinculo(await requireOwner(req)),
  // Perfil leve para o chat do Tri (foto e e-mail).
  'alinhamento:perfil': async (req) => {
    const owner = await requireOwner(req);
    await schemaReady;
    const foto = (await qs('SELECT foto_storage_id FROM aln_config WHERE owner_email = $1', [owner]))[0]?.foto_storage_id;
    return { email: owner, fotoUrl: fileUrl(req, foto) };
  },
  'alinhamento:lembretes': async (req) => {
    const owner = await requireOwner(req);
    const cfg = await getConfig(owner);
    if (!cfg.lembretesApp) return [];
    return lembretesPendentes(owner, cfg);
  },
};

export const alinhamentoConfigMutations = {
  // { valores: {chave: valor} } — chaves desconhecidas são ignoradas; valores fora da faixa são limitados.
  'alinhamento:salvarConfiguracoes': async (req, args) => {
    const owner = await requireOwner(req);
    await schemaReady;
    const atual = (await qs('SELECT dados FROM aln_config WHERE owner_email = $1', [owner]))[0]?.dados || {};
    const novos = { ...atual };
    for (const c of CAMPOS) {
      if (args?.valores && Object.prototype.hasOwnProperty.call(args.valores, c.chave)) novos[c.chave] = normalizar(c, args.valores[c.chave]);
    }
    if (novos.ritmoNoRitmo > novos.ritmoAdiantado) novos.ritmoNoRitmo = novos.ritmoAdiantado;
    if (novos.minMetasAnuais > novos.maxMetasAnuais) novos.minMetasAnuais = novos.maxMetasAnuais;
    await q(
      `INSERT INTO aln_config (owner_email, dados, updated_at) VALUES ($1, $2::jsonb, NOW())
       ON CONFLICT (owner_email) DO UPDATE SET dados = EXCLUDED.dados, updated_at = NOW()`,
      [owner, JSON.stringify(novos)]
    );
    cache.delete(owner);
    return { success: true, valores: await getConfig(owner) };
  },
  // Gera o código de vínculo (vale 30 min) e o link t.me/<bot>?start=<código>.
  'alinhamento:telegramConectar': async (req) => gerarCodigo(await requireOwner(req)),
  'alinhamento:telegramDesconectar': async (req) => {
    await desvincular(await requireOwner(req));
    return { success: true };
  },
  // { storageId | null } — foto de perfil enviada por /api/convex_upload.
  'alinhamento:salvarFotoPerfil': async (req, args) => {
    const owner = await requireOwner(req);
    await schemaReady;
    const id = args?.storageId ? String(args.storageId) : null;
    if (id && !/^[\w.-]{1,255}$/.test(id)) throw new Error('Arquivo inválido.');
    await q(
      `INSERT INTO aln_config (owner_email, foto_storage_id, updated_at) VALUES ($1, $2, NOW())
       ON CONFLICT (owner_email) DO UPDATE SET foto_storage_id = EXCLUDED.foto_storage_id, updated_at = NOW()`,
      [owner, id]
    );
    return { success: true, fotoUrl: fileUrl(req, id) };
  },
  'alinhamento:restaurarConfiguracoes': async (req) => {
    const owner = await requireOwner(req);
    await schemaReady;
    // Restaura limites e lembretes; a foto de perfil fica.
    await q(`UPDATE aln_config SET dados = '{}'::jsonb, updated_at = NOW() WHERE owner_email = $1`, [owner]);
    cache.delete(owner);
    return { success: true, valores: await getConfig(owner) };
  },
  // Envia agora um e-mail de teste com os lembretes pendentes (ou um aviso de que está tudo em dia).
  'alinhamento:testarLembreteEmail': async (req) => {
    const owner = await requireOwner(req);
    const cfg = await getConfig(owner);
    const pend = await lembretesPendentes(owner, cfg);
    const itens = pend.length ? pend : [{ emoji: '✅', titulo: 'Tudo em dia', texto: 'Nenhum lembrete pendente agora. Este é um e-mail de teste.' }];
    await sendEmail({ to: owner, subject: '🔱 Triforce: teste de lembretes', html: emailHtml(itens), text: itens.map((l) => `${l.titulo}\n${l.texto}`).join('\n\n') });
    return { success: true, enviados: itens.length };
  },
  'alinhamento:marcarLembreteVisto': async (req, args) => {
    const owner = await requireOwner(req);
    await schemaReady;
    const lista = [
      ...(args?.chave ? [String(args.chave)] : []),
      ...(Array.isArray(args?.chaves) ? args.chaves.map(String) : []),
    ]
      .map((s) => s.trim())
      .filter(Boolean);
    if (!lista.length) return { success: true, marcados: 0 };
    const ytChaves = lista.filter((c) => c.startsWith('yt:'));
    const outros = lista.filter((c) => !c.startsWith('yt:'));
    if (ytChaves.length) {
      const { cerebroPool } = await import('../db_cerebro.js');
      for (const c of ytChaves) {
        const [, fonteId, videoId] = c.split(':');
        if (fonteId && videoId) {
          const upd = await cerebroPool
            .query(
              'UPDATE cer_youtube_videos SET visto = true, visto_at = NOW() WHERE owner_email = $1 AND fonte_id = $2 AND video_id = $3 RETURNING fonte_id, titulo, link, notas',
              [owner, fonteId, videoId]
            )
            .catch(() => ({ rows: [] }));
          const v = upd.rows?.[0];
          if (v?.link) {
            await cerebroPool
              .query(
                `INSERT INTO cer_pesquisas (titulo, status, tipo, link, consumido, fonte_id, notas, owner_email)
                 SELECT $1, 'consumida', 'video', $2, true, $3, $4, $5
                 WHERE NOT EXISTS (SELECT 1 FROM cer_pesquisas WHERE owner_email = $5 AND link = $2)`,
                [String(v.titulo || 'Vídeo do YouTube').slice(0, 255), v.link, v.fonte_id, v.notas || null, owner]
              )
              .catch(() => {});
          }
        }
      }
    }
    for (const c of outros) {
      await q('INSERT INTO aln_lembretes_vistos (owner_email, chave) VALUES ($1, $2) ON CONFLICT DO NOTHING', [owner, c.slice(0, 255)]);
    }
    return { success: true, marcados: lista.length };
  },
};
