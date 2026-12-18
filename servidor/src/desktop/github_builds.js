import { compareVersions } from './feed.js';

// Dispara e acompanha a GitHub Action que compila o PDV (build-grillflow-desktop.yml).
// Usa o mesmo token da aba de APK do Triforce (GITHUB_ACTIONS_TOKEN no .env da VPS).

export const WORKFLOW_FILE = 'build-grillflow-desktop.yml';

// run-name do workflow: "PDV <slug> v<versão> publicar=<true|false>".
const RUN_TITLE = /^PDV (\S+) v(\d+\.\d+\.\d+) publicar=(true|false)$/;
const SLUG = /^[a-z0-9][a-z0-9_-]{0,59}$/;
const VERSION = /^\d+\.\d+\.\d+$/;

export function githubConfig(env = process.env) {
  return {
    token: String(env.GITHUB_ACTIONS_TOKEN || env.GITHUB_TOKEN || '').trim(),
    repo: String(env.GITHUB_REPO || 'flowsystemtmoficial/flowos').trim(),
    ref: String(env.GITHUB_REF || 'main').trim(),
  };
}

function headers(token) {
  return {
    Accept: 'application/vnd.github+json',
    Authorization: `Bearer ${token}`,
    'User-Agent': 'FlowOS-VPS',
    'X-GitHub-Api-Version': '2022-11-28',
  };
}

export function parseRunTitle(title) {
  const m = RUN_TITLE.exec(String(title ?? ''));
  return m ? { slug: m[1], version: m[2], publish: m[3] === 'true' } : null;
}

/** na_fila | rodando | sucesso | falhou | cancelado */
export function runState(status, conclusion) {
  if (status === 'queued' || status === 'waiting' || status === 'requested' || status === 'pending') return 'na_fila';
  if (status !== 'completed') return 'rodando';
  if (conclusion === 'success') return 'sucesso';
  if (conclusion === 'cancelled' || conclusion === 'skipped') return 'cancelado';
  return 'falhou';
}

/** Só as execuções disparadas pelo painel (as que têm o run-name esperado). */
export function summarizeRuns(apiRuns) {
  const out = [];
  for (const r of Array.isArray(apiRuns) ? apiRuns : []) {
    const info = parseRunTitle(r?.display_title ?? r?.name);
    if (!info) continue;
    out.push({
      id: r.id,
      ...info,
      state: runState(r.status, r.conclusion),
      url: r.html_url ?? null,
      createdAt: r.created_at ?? null,
    });
  }
  return out;
}

export const isActive = (run) => run.state === 'na_fila' || run.state === 'rodando';

/** Confere o pedido. Devolve mensagem de erro ou null. */
export function validateBuildRequest({ slug, version, publish, publishedVersion, runs = [] }) {
  if (!SLUG.test(String(slug ?? ''))) return 'Restaurante inválido.';
  if (!VERSION.test(String(version ?? ''))) return 'Versão inválida: use x.y.z (ex.: 1.0.6).';
  if (publish && publishedVersion && compareVersions(version, publishedVersion) <= 0) {
    return `A versão ${version} não é maior que a publicada (${publishedVersion}). Use uma versão maior.`;
  }
  if (runs.some(r => r.slug === slug && isActive(r))) {
    return `Já existe um build de "${slug}" em andamento. Aguarde terminar.`;
  }
  return null;
}

export class GithubError extends Error {
  constructor(message, status = 502) {
    super(message);
    this.status = status;
  }
}

export async function listBuildRuns(cfg, fetchImpl = fetch) {
  if (!cfg.token) return [];
  const res = await fetchImpl(
    `https://api.github.com/repos/${cfg.repo}/actions/workflows/${WORKFLOW_FILE}/runs?per_page=15&event=workflow_dispatch`,
    { headers: headers(cfg.token) },
  );
  if (!res.ok) throw new GithubError(`GitHub retornou HTTP ${res.status} ao listar os builds.`);
  const data = await res.json();
  return summarizeRuns(data?.workflow_runs);
}

export async function dispatchBuild(cfg, { slug, version, publish }, fetchImpl = fetch) {
  if (!cfg.token) {
    throw new GithubError('GITHUB_ACTIONS_TOKEN não configurado na VPS.', 503);
  }
  const res = await fetchImpl(
    `https://api.github.com/repos/${cfg.repo}/actions/workflows/${WORKFLOW_FILE}/dispatches`,
    {
      method: 'POST',
      headers: headers(cfg.token),
      body: JSON.stringify({
        ref: cfg.ref,
        // Entradas booleanas do workflow_dispatch vão como texto.
        inputs: { slug, version, publish: publish ? 'true' : 'false' },
      }),
    },
  );
  if (!res.ok) {
    const txt = await res.text().catch(() => '');
    throw new GithubError(`GitHub Actions retornou HTTP ${res.status}: ${txt || res.statusText}`);
  }
}
