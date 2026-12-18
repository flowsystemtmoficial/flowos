import fs from 'fs';
import path from 'path';
import { compareVersions } from './feed.js';

// Instalador (Setup.exe) de cada restaurante, guardado FORA da pasta do feed
// (public/desktop/grillflow-setup/<slug>/) para o feed continuar só com pacotes e manifestos.
// Nome: GrillFlow-<slug>-<versão>-Setup.exe. Só a versão mais nova é mantida.

const VERSION = /^\d+\.\d+\.\d+$/;

export const isValidVersion = (v) => VERSION.test(String(v ?? ''));

export const installerFileName = (slug, version) => `GrillFlow-${slug}-${version}-Setup.exe`;

function parseInstallerName(name, slug) {
  const m = /^GrillFlow-(.+)-(\d+\.\d+\.\d+)-Setup\.exe$/i.exec(String(name ?? ''));
  return m && m[1] === slug ? m[2] : null;
}

/** Instalador mais novo da pasta, ou null. */
export function readInstaller(dir, slug) {
  let names;
  try {
    names = fs.readdirSync(dir);
  } catch {
    return null;
  }
  let best = null;
  for (const name of names) {
    const version = parseInstallerName(name, slug);
    if (!version) continue;
    if (!best || compareVersions(version, best.version) > 0) best = { name, version };
  }
  if (!best) return null;
  const st = fs.statSync(path.join(dir, best.name));
  return { name: best.name, version: best.version, bytes: st.size, publishedAt: st.mtime.toISOString() };
}

/** Apaga os instaladores antigos do slug (mantém só `keepName`). */
export function pruneInstallers(dir, slug, keepName) {
  for (const name of fs.readdirSync(dir)) {
    if (name !== keepName && parseInstallerName(name, slug)) fs.rmSync(path.join(dir, name), { force: true });
  }
}
