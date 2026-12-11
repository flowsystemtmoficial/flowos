import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

export const root = fileURLToPath(new URL('../../', import.meta.url));
export const products = JSON.parse(fs.readFileSync(new URL('./products.json', import.meta.url), 'utf8'));
const slash = value => value.replaceAll('\\', '/');

// Tokenize strings and nested Dart comments instead of matching keywords inside
// documentation, UI copy or multiline prompts embedded in the source.
export function directiveUris(source) {
  const tokens = [];
  let i = 0;
  while (i < source.length) {
    if (/\s/.test(source[i])) { i++; continue; }
    if (source.startsWith('//', i)) {
      const end = source.indexOf('\n', i + 2);
      i = end < 0 ? source.length : end + 1;
      continue;
    }
    if (source.startsWith('/*', i)) {
      let depth = 1;
      i += 2;
      while (i < source.length && depth) {
        if (source.startsWith('/*', i)) { depth++; i += 2; }
        else if (source.startsWith('*/', i)) { depth--; i += 2; }
        else i++;
      }
      continue;
    }
    const raw = source[i] === 'r' && /['"]/.test(source[i + 1] || '');
    if (raw) i++;
    if (/['"]/.test(source[i])) {
      const quote = source[i];
      const delimiter = source.startsWith(quote.repeat(3), i) ? quote.repeat(3) : quote;
      i += delimiter.length;
      const start = i;
      while (i < source.length && !source.startsWith(delimiter, i)) {
        if (!raw && source[i] === '\\') i += 2;
        else i++;
      }
      tokens.push({ string: source.slice(start, i) });
      i += delimiter.length;
    } else if (/[a-zA-Z_$]/.test(source[i])) {
      const start = i++;
      while (i < source.length && /[a-zA-Z0-9_$]/.test(source[i])) i++;
      tokens.push({ text: source.slice(start, i) });
    } else tokens.push({ text: source[i++] });
  }
  const uris = [];
  for (let index = 0; index < tokens.length; index++) {
    if (!['import', 'export', 'part'].includes(tokens[index].text) || tokens[index + 1]?.string === undefined) continue;
    for (index++; index < tokens.length && tokens[index].text !== ';'; index++) {
      if (tokens[index].string !== undefined) uris.push(tokens[index].string);
    }
  }
  return uris;
}

// Follow every quoted URI in import/export/part directives, including conditional
// web/native imports. Unresolved local dependencies force a conservative rebuild.
export function dependencies(entrypoint, read = file => fs.readFileSync(path.join(root, file), 'utf8'), parsed = new Map()) {
  const seen = new Set();
  let uncertain = false;
  function visit(file) {
    if (seen.has(file)) return;
    seen.add(file);
    let uris;
    try {
      if (!parsed.has(file)) parsed.set(file, directiveUris(read(file)));
      uris = parsed.get(file);
    } catch { uncertain = true; return; }
    for (const uri of uris) {
        if (uri.startsWith('dart:')) continue;
        if (uri.startsWith('package:') && !uri.startsWith('package:flow_os/')) continue;
        if (uri.includes(':') && !uri.startsWith('package:flow_os/')) { uncertain = true; continue; }
        const dependency = uri.startsWith('package:flow_os/')
          ? `frontend/lib/${uri.slice('package:flow_os/'.length)}`
          : slash(path.posix.normalize(path.posix.join(path.posix.dirname(file), uri)));
        if (!dependency.startsWith('frontend/lib/')) { uncertain = true; continue; }
        visit(dependency);
    }
  }
  visit(`frontend/${entrypoint}`);
  return { files: seen, uncertain };
}

export function productGraphs(catalog = products, read = file => fs.readFileSync(path.join(root, file), 'utf8')) {
  const parsed = new Map();
  return Object.fromEntries(Object.entries(catalog).map(([name, product]) =>
    [name, dependencies(product.entrypoint, read, parsed)]));
}

export function selectProducts(changed, graphs, catalog = products) {
  const names = Object.keys(catalog);
  const relevant = changed.filter(file => file.startsWith('frontend/') || file.startsWith('scripts/ci/') ||
    file.startsWith('.github/workflows/') || file.startsWith('.github/actions/') || file === '.node-version');
  if (!relevant.length) return [];
  // Deleted/renamed files may have disappeared from today's dependency graph.
  // Any unrecognized frontend file, assets or configuration invalidates all apps.
  if (relevant.some(file => !file.startsWith('frontend/lib/') || !file.endsWith('.dart') ||
      !names.some(name => graphs[name].files.has(file)))) return names;
  return names.filter(name => graphs[name].uncertain || relevant.some(file => graphs[name].files.has(file)));
}

export function changedFiles(base, head = 'HEAD') {
  if (!base || /^0+$/.test(base)) throw new Error('No usable base revision');
  return execFileSync('git', ['diff', '--name-only', '--no-renames', '-z', base, head], { cwd: root })
    .toString().split('\0').filter(Boolean);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const graphs = productGraphs();
  let selected;
  try {
    selected = process.env.FORCE_ALL === 'true' ? Object.keys(products)
      : selectProducts(changedFiles(process.env.BASE_SHA, process.env.HEAD_SHA || 'HEAD'), graphs);
  } catch (error) {
    console.warn(`Building all products: ${error.message}`);
    selected = Object.keys(products);
  }
  const matrix = { include: selected.map(flavor => ({ flavor })) };
  console.log(JSON.stringify(matrix, null, 2));
  if (process.env.GITHUB_OUTPUT) fs.appendFileSync(process.env.GITHUB_OUTPUT,
    `matrix=${JSON.stringify(matrix)}\nhas_changes=${selected.length > 0}\n`);
}
