// ============================================================
// alinhamento_push_routes.js — Triforce: avisos por Web Push (app aberto ou fechado)
//   O navegador se inscreve (service worker em frontend/web/push-sw.js) e dois jobs enviam:
//   lembretes pendentes (a cada 5 min) e builds de APK concluídos (a cada 2 min, só admin).
//   Sem VAPID_PUBLIC_KEY/VAPID_PRIVATE_KEY no .env o push fica desligado.
// ============================================================
import webpush from 'web-push';
import { pool } from '../db.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { requireOwner } from './alinhamento_routes.js';
import { getConfig, lembretesPendentes } from './alinhamento_config_routes.js';
import { isFlowosAdminRole } from './apk_download_routes.js';

const q = (sql, params) => alinhamentoPool.query(sql, params).then((r) => r.rows);

let vapidPronto = null;
function pushAtivo() {
  if (vapidPronto !== null) return vapidPronto;
  const publica = (process.env.VAPID_PUBLIC_KEY || '').trim();
  const privada = (process.env.VAPID_PRIVATE_KEY || '').trim();
  vapidPronto = false;
  if (publica && privada) {
    try {
      webpush.setVapidDetails((process.env.VAPID_SUBJECT || 'https://fgaos.com.br').trim(), publica, privada);
      vapidPronto = true;
    } catch (err) {
      console.error('[Triforce Push] Chaves VAPID inválidas:', err.message);
    }
  }
  return vapidPronto;
}

let schema = null;
function schemaReady() {
  schema ??= alinhamentoPool
    .query(`
      CREATE TABLE IF NOT EXISTS aln_push_subs (
        endpoint TEXT PRIMARY KEY,
        owner_email VARCHAR(255) NOT NULL,
        subscription JSONB NOT NULL,
        admin BOOLEAN NOT NULL DEFAULT FALSE,
        criado_em TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE TABLE IF NOT EXISTS aln_push_log (
        owner_email VARCHAR(255) NOT NULL,
        chave VARCHAR(255) NOT NULL,
        enviado_em TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, chave)
      );
    `)
    .catch((err) => {
      schema = null;
      throw err;
    });
  return schema;
}

// O servidor faz requisições para o endpoint informado: só aceita os serviços de push dos navegadores.
const HOSTS_DE_PUSH = [
  'fcm.googleapis.com',
  '.push.services.mozilla.com',
  '.notify.windows.com',
  'web.push.apple.com',
];

function inscricaoValida(s) {
  try {
    const url = new URL(s.endpoint);
    const host = url.hostname;
    return url.protocol === 'https:'
      && HOSTS_DE_PUSH.some((h) => (h.startsWith('.') ? host.endsWith(h) : host === h))
      && !!s.keys?.p256dh && !!s.keys?.auth;
  } catch {
    return false;
  }
}

async function jaEnviadas(owner, chaves) {
  const rows = await q('SELECT chave FROM aln_push_log WHERE owner_email = $1 AND chave = ANY($2::text[])', [owner, chaves]);
  return new Set(rows.map((r) => r.chave));
}

const registrar = (owner, chaves) =>
  q('INSERT INTO aln_push_log (owner_email, chave) SELECT $1, unnest($2::text[]) ON CONFLICT DO NOTHING', [owner, chaves]);

/** Envia um aviso a cada navegador; apaga as inscrições que o serviço de push já não reconhece. */
async function enviar(subs, aviso) {
  let entregues = 0;
  await Promise.all(subs.map(async ({ endpoint, subscription }) => {
    try {
      await webpush.sendNotification(subscription, JSON.stringify(aviso), { TTL: 24 * 60 * 60, urgency: 'high' });
      entregues += 1;
    } catch (err) {
      if (err.statusCode === 404 || err.statusCode === 410) {
        await q('DELETE FROM aln_push_subs WHERE endpoint = $1', [endpoint]);
      } else {
        console.error('[Triforce Push] Falha no envio:', err.statusCode || err.message);
      }
    }
  }));
  return entregues;
}

async function pendentes(owner) {
  const cfg = await getConfig(owner);
  return cfg.lembretesApp ? lembretesPendentes(owner, cfg) : [];
}

// ── Job: lembretes ──────────────────────────────────────────
let enviandoLembretes = false;
export async function runAlinhamentoPushLembretes() {
  if (!pushAtivo() || enviandoLembretes) return { sent: 0 };
  enviandoLembretes = true;
  let sent = 0;
  try {
    await schemaReady();
    const owners = await q('SELECT DISTINCT owner_email FROM aln_push_subs', []);
    for (const { owner_email: owner } of owners) {
      try {
        const pend = await pendentes(owner);
        if (!pend.length) continue;
        const ja = await jaEnviadas(owner, pend.map((p) => p.chave));
        const novos = pend.filter((p) => !ja.has(p.chave));
        if (!novos.length) continue;
        const subs = await q('SELECT endpoint, subscription FROM aln_push_subs WHERE owner_email = $1', [owner]);
        for (const l of novos) {
          const ok = await enviar(subs, {
            chave: l.chave, titulo: `${l.emoji} ${l.titulo}`, texto: l.texto, rota: l.rota, badge: pend.length,
          });
          if (ok) {
            await registrar(owner, [l.chave]);
            sent += 1;
          }
        }
      } catch (err) {
        console.error(`[Triforce Push] Lembretes de ${owner}:`, err.message);
      }
    }
    await q(`DELETE FROM aln_push_log WHERE enviado_em < NOW() - INTERVAL '400 days'`, []);
  } finally {
    enviandoLembretes = false;
  }
  return { sent };
}

// ── Job: builds de APK ──────────────────────────────────────
// Mesmos nomes e telas de frontend/lib/features/alinhamento/data/triforce_build_watcher.dart.
const BUILDS = {
  fitflow: ['FitFlow', '/alinhamento/operacao/plataformas/fitflow/versoes'],
  sentinela: ['Sentinela GPS', '/alinhamento/operacao/plataformas/sentinela/versoes'],
  autoflow: ['AutoFlow', '/alinhamento/operacao/plataformas/autoflow/versoes'],
  imobgrowth: ['ImobGrowth', '/alinhamento/operacao/infra-ia/imobgrowth/app'],
  corretorlink: ['CorretorLink', '/alinhamento/operacao/plataformas/corretorlink/versoes'],
  bioflow: ['BioFlow', '/alinhamento/operacao/plataformas/bioflow/versoes'],
  triforce: ['Triforce', '/alinhamento/operacao/plataformas/triforce/versoes'],
};
// Só avisa o que terminou há pouco: sobrevive ao restart da API sem despejar o histórico.
const JANELA_BUILD_MS = 30 * 60 * 1000;

async function buildsConcluidos() {
  const token = (process.env.GITHUB_ACTIONS_TOKEN || process.env.GITHUB_TOKEN || '').trim();
  if (!token) return [];
  const repo = (process.env.GITHUB_REPO || 'flowsystemtmoficial/flowos').trim();
  const res = await fetch(`https://api.github.com/repos/${repo}/actions/runs?event=workflow_dispatch&status=completed&per_page=30`, {
    headers: {
      Accept: 'application/vnd.github+json',
      Authorization: `Bearer ${token}`,
      'User-Agent': 'FlowOS-VPS',
      'X-GitHub-Api-Version': '2022-11-28',
    },
  });
  if (!res.ok) throw new Error(`GitHub Actions HTTP ${res.status}`);
  const { workflow_runs: runs = [] } = await res.json();
  return runs.flatMap((r) => {
    const wf = /build-([a-z]+)-apk\.yml/.exec(r.path || '')?.[1];
    const fim = Date.parse(r.updated_at);
    if (!wf || !BUILDS[wf] || Date.now() - fim > JANELA_BUILD_MS) return [];
    const [app, rota] = BUILDS[wf];
    const [titulo, texto] = r.conclusion === 'success'
      ? [`✅ Build do ${app} #${r.run_number} concluído`, 'APK pronto para distribuição.']
      : r.conclusion === 'cancelled'
        ? [`⚠️ Build do ${app} #${r.run_number} cancelado`, 'A execução foi cancelada no GitHub Actions.']
        : [`❌ Build do ${app} #${r.run_number} falhou`, 'Houve erro na compilação.'];
    return [{ chave: `build:${wf}:${r.id}`, titulo, texto, rota, fim }];
  });
}

let enviandoBuilds = false;
export async function runAlinhamentoPushBuilds() {
  if (!pushAtivo() || enviandoBuilds) return { sent: 0 };
  enviandoBuilds = true;
  let sent = 0;
  try {
    await schemaReady();
    const admins = await q(
      'SELECT owner_email, MIN(criado_em) AS desde FROM aln_push_subs WHERE admin GROUP BY owner_email',
      []
    );
    if (!admins.length) return { sent };
    const builds = await buildsConcluidos();
    for (const { owner_email: owner, desde } of admins) {
      if (!builds.length) break;
      const ja = await jaEnviadas(owner, builds.map((b) => b.chave));
      const novos = builds.filter((b) => !ja.has(b.chave) && b.fim > new Date(desde).getTime());
      if (!novos.length) continue;
      const subs = await q('SELECT endpoint, subscription FROM aln_push_subs WHERE owner_email = $1 AND admin', [owner]);
      const base = (await pendentes(owner)).length;
      for (const [i, { fim, ...aviso }] of novos.entries()) {
        if (await enviar(subs, { ...aviso, badge: base + i + 1 })) {
          await registrar(owner, [aviso.chave]);
          sent += 1;
        }
      }
    }
  } finally {
    enviandoBuilds = false;
  }
  return { sent };
}

export const alinhamentoPushQueries = {
  'alinhamento:pushChave': async (req) => {
    await requireOwner(req);
    return { chave: pushAtivo() ? process.env.VAPID_PUBLIC_KEY.trim() : null };
  },
};

export const alinhamentoPushMutations = {
  // { subscription } — o JSON de PushSubscription do navegador.
  'alinhamento:pushInscrever': async (req, args) => {
    const owner = await requireOwner(req);
    const sub = args?.subscription;
    if (!inscricaoValida(sub)) return { success: false };
    await schemaReady();
    const { rows } = await pool.query('SELECT role FROM auth_users WHERE LOWER(email) = $1 LIMIT 1', [owner]);
    const primeira = !(await q('SELECT 1 FROM aln_push_subs WHERE owner_email = $1 LIMIT 1', [owner])).length;
    await q(
      `INSERT INTO aln_push_subs (endpoint, owner_email, subscription, admin) VALUES ($1, $2, $3::jsonb, $4)
       ON CONFLICT (endpoint) DO UPDATE SET owner_email = $2, subscription = $3::jsonb, admin = $4`,
      [sub.endpoint, owner, JSON.stringify(sub), isFlowosAdminRole(rows[0]?.role)]
    );
    // Ao ativar, o que já estava pendente está no sino: não vira uma rajada de avisos.
    if (primeira) {
      const pend = await pendentes(owner);
      if (pend.length) await registrar(owner, pend.map((p) => p.chave));
    }
    return { success: true };
  },
  'alinhamento:pushRemover': async (req, args) => {
    const owner = await requireOwner(req);
    await schemaReady();
    await q('DELETE FROM aln_push_subs WHERE endpoint = $1 AND owner_email = $2', [String(args?.endpoint || ''), owner]);
    return { success: true };
  },
};
