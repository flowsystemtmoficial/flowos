const fs = require('fs');
const path = require('path');

const PUBSPEC_PATH = path.join(__dirname, '..', 'pubspec.yaml');
const BACKUP_PATH = path.join(__dirname, '..', 'pubspec.yaml.bak');
const ASSETS_ROOT = path.join(__dirname, '..', 'assets');
const STASH_ROOT = path.join(__dirname, '..', '.asset_filter_stash');
const LOCK_PATH = path.join(__dirname, '..', '.asset_filter.lock');

const flavor = process.argv[2];

if (!flavor) {
  console.error('Erro: informe o flavor como argumento (ex: node filter_assets.js tracker)');
  process.exit(1);
}

const commonPatterns = ['fonts/', 'icons/', 'suporte/'];

const TRIFORCE_PATTERNS = [
  'branding/',
  'logos/FGA OS/',
  'logos/agendaos/logo-agendaos.png',
  'logos/sentinelagps/sentinelagps.png',
  'images/logo-atualizada.png',
  'MOTOS/broz2016.png',
];

const flavorPatterns = {
  tracker: [
    'logos/sentinelagps/',
    'capas/guardian/',
    'capas/guardiantracker/',
    'MOTOS/',
    'abertura-sentinelaGPS.mp4',
  ],
  barberflow: [
    'logos/agendaos/',
    'capas/barberflow/',
    'capas/tattooflow/',
    'cortes/',
    'abertura-agendaOS.mp4',
    'flowos_login.mp4',
    'video_login.mp4',
    'assets/images/',
  ],
  grillflow: [
    'capas/grillflow/',
    'grillflow/biblioteca/',
    'cardapio/',
    'grillflow_login.mp4',
    'assets/images/',
  ],
  admin: [
    'logos/FGA OS/',
    'imagens/',
    'capas/',
    'patrocinios.png',
    'planoseassinatura.png',
    'preferenciasapp.png',
    'mercadopago.png',
  ],
  fitflow: [
    'capas/fitflow/',
    'assets/images/',
    'patrocinios.png',
    'preferenciasapp.png',
    'planoseassinatura.png',
    'mercadopago.png',
    'logo-john.png',
  ],
  triforce: TRIFORCE_PATTERNS,
  // Rodam sobre as telas/widgets do Triforce (BioFlow usa o flavor `alinhamento`; Cérebro e Financeiro
  // importam aln_page_widgets/assistente_bot) e o FlowLogo, então precisam do mesmo conjunto.
  bioflow: TRIFORCE_PATTERNS,
  cerebro: TRIFORCE_PATTERNS,
  financeiro: TRIFORCE_PATTERNS,
  autoflow: [
    'logos/FGA OS/',
  ],
  imobgrowth: [
    'logos/FGA OS/',
  ],
  corretorlink: [
    'logos/FGA OS/',
  ],
};

const FITFLOW_EXCLUDED_CAPAS_DIRS = new Set([
  'guardian',
  'guardiantracker',
  'barberflow',
  'tattooflow',
  'grillflow',
]);

const FITFLOW_OTHER_CAPAS = [
  'capas/guardian/',
  'capas/guardiantracker/',
  'capas/barberflow/',
  'capas/tattooflow/',
  'capas/grillflow/',
];

let activeFlavor = flavor.toLowerCase();
if (activeFlavor === 'barber' || activeFlavor === 'barberflow') {
  activeFlavor = 'barberflow';
} else if (activeFlavor === 'tracker' || activeFlavor === 'sentinelagps' || activeFlavor === 'sentinela') {
  activeFlavor = 'tracker';
} else if (activeFlavor === 'admin' || activeFlavor === 'flowos-admin' || activeFlavor === 'fgaos') {
  activeFlavor = 'admin';
}

if (flavor !== 'restore' && !Object.hasOwn(flavorPatterns, activeFlavor)) {
  console.error(`Erro: flavor '${flavor}' desconhecido. Nenhum asset foi alterado.`);
  process.exit(1);
}
const patterns = flavorPatterns[activeFlavor] || [];

function yamlAssetLine(relPath) {
  return relPath.includes(' ') || /[^a-zA-Z0-9_./-]/.test(relPath)
    ? `    - "${relPath}"`
    : `    - ${relPath}`;
}

function expandDirFiles(relDir, { excludeSuffixes = [] } = {}) {
  const abs = path.join(__dirname, '..', relDir);
  const out = [];
  if (!fs.existsSync(abs)) return out;

  for (const entry of fs.readdirSync(abs)) {
    if (excludeSuffixes.some((s) => entry.endsWith(s))) continue;
    const full = path.join(abs, entry);
    if (!fs.statSync(full).isFile()) continue;
    out.push(yamlAssetLine(`${relDir.replace(/\\/g, '/')}/${entry}`));
  }
  return out;
}

function expandFitflowCapasAssets() {
  const capasDir = path.join(ASSETS_ROOT, 'capas');
  const out = [];
  if (!fs.existsSync(capasDir)) return out;

  for (const entry of fs.readdirSync(capasDir)) {
    if (FITFLOW_EXCLUDED_CAPAS_DIRS.has(entry)) continue;
    const full = path.join(capasDir, entry);
    const stat = fs.statSync(full);
    if (stat.isFile()) {
      out.push(yamlAssetLine(`assets/capas/${entry}`));
    } else if (stat.isDirectory() && entry === 'fitflow') {
      out.push('    - assets/capas/fitflow/');
    }
  }
  return out;
}

function normalizeAssetPath(relFromAssets) {
  return `assets/${relFromAssets.replace(/\\/g, '/')}`;
}

function shouldKeepFile(relFromAssets) {
  const assetPath = normalizeAssetPath(relFromAssets);
  if (commonPatterns.some((p) => assetPath.includes(p))) return true;
  if (activeFlavor === 'fitflow' && assetPath.includes('capas/')) {
    return !FITFLOW_OTHER_CAPAS.some((p) => assetPath.includes(p));
  }
  return patterns.some((p) => assetPath.includes(p));
}

function walkFiles(root, base, out) {
  if (!fs.existsSync(root)) return;
  for (const entry of fs.readdirSync(root)) {
    const full = path.join(root, entry);
    const rel = base ? `${base}/${entry}` : entry;
    const stat = fs.statSync(full);
    if (stat.isDirectory()) walkFiles(full, rel, out);
    else out.push({ rel, full, size: stat.size });
  }
}

function restorePubspec() {
  if (!fs.existsSync(BACKUP_PATH)) return false;
  fs.copyFileSync(BACKUP_PATH, PUBSPEC_PATH);
  fs.unlinkSync(BACKUP_PATH);
  console.log('pubspec.yaml restaurado com sucesso a partir do backup.');
  return true;
}

function restoreStash() {
  if (!fs.existsSync(STASH_ROOT)) return 0;
  const files = [];
  walkFiles(STASH_ROOT, '', files);
  let n = 0;
  for (const file of files) {
    const dest = path.join(ASSETS_ROOT, file.rel);
    fs.mkdirSync(path.dirname(dest), { recursive: true });
    if (fs.existsSync(dest)) fs.unlinkSync(file.full);
    else fs.renameSync(file.full, dest);
    n += 1;
  }
  fs.rmSync(STASH_ROOT, { recursive: true, force: true });
  if (n > 0) console.log(`Assets restaurados do stash: ${n} arquivos.`);
  return n;
}

function clearLock() {
  try {
    fs.unlinkSync(LOCK_PATH);
  } catch {
    // ignore
  }
}

function restoreAll() {
  const restoredPubspec = restorePubspec();
  const restoredFiles = restoreStash();
  clearLock();
  return restoredPubspec || restoredFiles > 0;
}

function writeLock() {
  const owner = String(process.env.ASSET_FILTER_OWNER_PID || process.pid).trim();
  fs.writeFileSync(LOCK_PATH, `${owner}\n`);
}

function stashUnwantedFiles() {
  fs.mkdirSync(STASH_ROOT, { recursive: true });
  const files = [];
  walkFiles(ASSETS_ROOT, '', files);
  let n = 0;
  let bytes = 0;
  let keptBytes = 0;
  for (const file of files) {
    if (shouldKeepFile(file.rel)) {
      keptBytes += file.size;
      continue;
    }
    const dest = path.join(STASH_ROOT, file.rel);
    fs.mkdirSync(path.dirname(dest), { recursive: true });
    fs.renameSync(file.full, dest);
    n += 1;
    bytes += file.size;
  }
  console.log(
    `Stash: ${n} arquivos fora do flavor (${(bytes / 1e6).toFixed(1)} MB). ` +
      `Restam ${(keptBytes / 1e6).toFixed(1)} MB em assets/.`,
  );
}

if (flavor === 'restore') {
  if (!restoreAll()) {
    console.log('Nenhum arquivo de backup encontrado para restaurar.');
  }
  process.exit(0);
}

if (!fs.existsSync(PUBSPEC_PATH)) {
  console.error('Erro: arquivo pubspec.yaml não encontrado em:', PUBSPEC_PATH);
  process.exit(1);
}

restoreAll();

if (patterns.length === 0) {
  console.warn(`Aviso: flavor '${flavor}' desconhecido. Usando padrões comuns apenas.`);
}

console.log(`Filtrando assets para o flavor: ${activeFlavor}`);
console.log('Padrões ativos:', [...commonPatterns, ...patterns]);

fs.copyFileSync(PUBSPEC_PATH, BACKUP_PATH);
console.log('Backup do pubspec.yaml criado.');

const pubspecContent = fs.readFileSync(PUBSPEC_PATH, 'utf8');
const lines = pubspecContent.split('\n');
const filteredLines = [];
let inAssetsSection = false;

for (let i = 0; i < lines.length; i++) {
  const line = lines[i];

  if (line.trim() === 'assets:') {
    inAssetsSection = true;
    filteredLines.push(line);
    continue;
  }

  if (
    inAssetsSection &&
    line.length > 0 &&
    !line.startsWith('    -') &&
    !line.startsWith('  assets:') &&
    line.trim().length > 0 &&
    !line.startsWith(' ')
  ) {
    inAssetsSection = false;
  }

  if (inAssetsSection && line.trim().startsWith('-')) {
    const assetPath = line.replace(/^\s*-\s*["']?/, '').replace(/["']?\s*$/, '');
    const isCommon = commonPatterns.some((p) => assetPath.includes(p));
    const isFlavorSpecific = patterns.some((p) => assetPath.includes(p));
    let shouldKeep = isCommon || isFlavorSpecific;

    if (activeFlavor === 'fitflow' && (assetPath === 'assets/capas/' || assetPath === 'assets/capas')) {
      for (const expandedLine of expandFitflowCapasAssets()) {
        filteredLines.push(expandedLine);
        console.log(`  [Mantido] ${expandedLine.trim().replace(/^-\s*/, '')}`);
      }
      continue;
    }

    if (activeFlavor === 'fitflow' && (assetPath === 'assets/images/' || assetPath === 'assets/images')) {
      for (const expandedLine of expandDirFiles('assets/images', { excludeSuffixes: ['.backup'] })) {
        filteredLines.push(expandedLine);
        console.log(`  [Mantido] ${expandedLine.trim().replace(/^-\s*/, '')}`);
      }
      continue;
    }

    if (activeFlavor === 'fitflow' && assetPath.includes('capas/')) {
      if (FITFLOW_OTHER_CAPAS.some((p) => assetPath.includes(p))) {
        shouldKeep = false;
      }
    }

    if (shouldKeep) {
      filteredLines.push(line);
      console.log(`  [Mantido] ${assetPath}`);
    } else {
      console.log(`  [Removido] ${assetPath}`);
    }
  } else {
    filteredLines.push(line);
  }
}

fs.writeFileSync(PUBSPEC_PATH, filteredLines.join('\n'), 'utf8');
console.log('pubspec.yaml atualizado com assets filtrados.');
stashUnwantedFiles();
writeLock();
