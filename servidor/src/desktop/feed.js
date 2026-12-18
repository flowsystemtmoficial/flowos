import fs from 'fs';
import path from 'path';

// Feed Velopack do GrillFlow Desktop: public/desktop/grillflow/<slug>/
// Cada slug tem `releases.win.json` (lista de pacotes), `RELEASES` (formato antigo) e os .nupkg.

const SEMVER = /^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$/;

function stripBom(text) {
  return String(text ?? '').replace(/^\uFEFF/, '');
}

/** Compara versões x.y.z (ignora sufixo de pré-release). Devolve -1, 0 ou 1. */
export function compareVersions(a, b) {
  const pa = String(a).split(/[-+]/)[0].split('.').map(n => parseInt(n, 10) || 0);
  const pb = String(b).split(/[-+]/)[0].split('.').map(n => parseInt(n, 10) || 0);
  for (let i = 0; i < 3; i++) {
    const d = (pa[i] || 0) - (pb[i] || 0);
    if (d !== 0) return d < 0 ? -1 : 1;
  }
  return 0;
}

/** Lê os pacotes do `releases.win.json`. Devolve [] se o texto for inválido. */
export function parseReleasesJson(text) {
  try {
    const data = JSON.parse(stripBom(text));
    const assets = Array.isArray(data?.Assets) ? data.Assets : [];
    return assets
      .filter(a => a && typeof a.Version === 'string' && SEMVER.test(a.Version))
      .map(a => ({
        version: a.Version,
        type: a.Type === 'Delta' ? 'delta' : 'full',
        fileName: String(a.FileName || ''),
        bytes: Number(a.Size) || 0,
      }));
  } catch {
    return [];
  }
}

/** Lê o formato antigo: `<sha1> <arquivo>.nupkg <tamanho>` por linha. */
export function parseLegacyReleases(text) {
  const out = [];
  for (const line of stripBom(text).split(/\r?\n/)) {
    const m = line.trim().match(/^\S+\s+(\S+?-(\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?)-(full|delta)\.nupkg)\s+(\d+)/i);
    if (m) out.push({ version: m[2], type: m[3].toLowerCase(), fileName: m[1], bytes: Number(m[4]) || 0 });
  }
  return out;
}

/** Resume o feed de um cliente: versão publicada (maior pacote completo) e histórico. */
export function summarizeFeed({ releasesJson, legacyReleases, files = [] }) {
  let packages = releasesJson ? parseReleasesJson(releasesJson) : [];
  if (!packages.length && legacyReleases) packages = parseLegacyReleases(legacyReleases);

  const byName = new Map(files.map(f => [f.name, f]));
  const full = packages.filter(p => p.type === 'full');
  full.sort((a, b) => compareVersions(b.version, a.version));
  const latest = full[0] || null;

  const history = full.map(p => ({
    version: p.version,
    fileName: p.fileName,
    bytes: p.bytes,
    publishedAt: byName.get(p.fileName)?.mtime ?? null,
    present: byName.has(p.fileName),
  }));

  return {
    version: latest?.version ?? null,
    publishedAt: latest ? byName.get(latest.fileName)?.mtime ?? null : null,
    bytes: latest?.bytes ?? 0,
    // Feed quebrado: aponta para um pacote que não está na pasta (upload interrompido).
    broken: latest ? !byName.has(latest.fileName) : files.length > 0,
    history,
    fileCount: files.length,
  };
}

function readText(file) {
  try {
    return fs.readFileSync(file, 'utf8');
  } catch {
    return null;
  }
}

/** Resume o feed lendo a pasta do slug no disco. */
export function readFeedSummary(dir) {
  let files = [];
  try {
    files = fs.readdirSync(dir).map(name => {
      const st = fs.statSync(path.join(dir, name));
      return { name, bytes: st.size, mtime: st.mtime.toISOString() };
    });
  } catch {
    return summarizeFeed({ files: [] });
  }
  return summarizeFeed({
    releasesJson: readText(path.join(dir, 'releases.win.json')),
    legacyReleases: readText(path.join(dir, 'RELEASES')),
    files,
  });
}

/** Slugs que já têm pasta de feed. */
export function listFeedSlugs(root) {
  try {
    return fs
      .readdirSync(root, { withFileTypes: true })
      .filter(e => e.isDirectory())
      .map(e => e.name)
      .sort();
  } catch {
    return [];
  }
}

/** Extrai a versão do nome de um pacote (`<id>-1.0.6-full.nupkg`). */
export function versionFromPackageName(fileName) {
  const m = String(fileName).match(/-(\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?)-(?:full|delta)\.nupkg$/i);
  return m ? m[1] : null;
}

/** Arquivos aceitos no feed: pacotes e manifestos do Velopack. */
export function isFeedFileName(name) {
  const base = String(name ?? '').replace(/\\/g, '/').split('/').pop();
  return /\.nupkg$/i.test(base) || /^(RELEASES|releases\.|assets\.)/i.test(base);
}
