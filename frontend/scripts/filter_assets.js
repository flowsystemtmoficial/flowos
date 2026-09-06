const fs = require('fs');
const path = require('path');

const PUBSPEC_PATH = path.join(__dirname, '..', 'pubspec.yaml');
const BACKUP_PATH = path.join(__dirname, '..', 'pubspec.yaml.bak');
const ASSETS_ROOT = path.join(__dirname, '..', 'assets');

const flavor = process.argv[2];

if (!flavor) {
  console.error('Erro: informe o flavor como argumento (ex: node filter_assets.js tracker)');
  process.exit(1);
}

if (flavor === 'restore') {
  if (fs.existsSync(BACKUP_PATH)) {
    fs.copyFileSync(BACKUP_PATH, PUBSPEC_PATH);
    fs.unlinkSync(BACKUP_PATH);
    console.log('pubspec.yaml restaurado com sucesso a partir do backup.');
  } else {
    console.log('Nenhum arquivo de backup encontrado para restaurar.');
  }
  process.exit(0);
}

if (!fs.existsSync(PUBSPEC_PATH)) {
  console.error('Erro: arquivo pubspec.yaml não encontrado em:', PUBSPEC_PATH);
  process.exit(1);
}

if (!fs.existsSync(BACKUP_PATH)) {
  fs.copyFileSync(PUBSPEC_PATH, BACKUP_PATH);
  console.log('Backup do pubspec.yaml criado.');
}

const pubspecContent = fs.readFileSync(PUBSPEC_PATH, 'utf8');
const lines = pubspecContent.split('\n');
const filteredLines = [];
let inAssetsSection = false;

const commonPatterns = ['fonts/', 'icons/', 'suporte/'];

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
    'images/',
  ],
  grillflow: [
    'capas/grillflow/',
    'grillflow/biblioteca/',
    'cardapio/',
    'grillflow_login.mp4',
    'images/',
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
    'images/',
    'patrocinios.png',
    'preferenciasapp.png',
    'planoseassinatura.png',
    'mercadopago.png',
  ],
};

const FITFLOW_EXCLUDED_CAPAS_DIRS = new Set([
  'guardian',
  'guardiantracker',
  'barberflow',
  'tattooflow',
  'grillflow',
]);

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

let activeFlavor = flavor.toLowerCase();
if (activeFlavor === 'barber' || activeFlavor === 'barberflow') {
  activeFlavor = 'barberflow';
} else if (activeFlavor === 'tracker' || activeFlavor === 'sentinelagps' || activeFlavor === 'sentinela') {
  activeFlavor = 'tracker';
} else if (activeFlavor === 'admin' || activeFlavor === 'flowos-admin' || activeFlavor === 'fgaos') {
  activeFlavor = 'admin';
}

const patterns = flavorPatterns[activeFlavor] || [];
if (patterns.length === 0) {
  console.warn(`Aviso: flavor '${flavor}' desconhecido. Usando padrões comuns apenas.`);
}

console.log(`Filtrando assets para o flavor: ${activeFlavor}`);
console.log('Padrões ativos:', [...commonPatterns, ...patterns]);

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
      const otherFlavorsCapas = [
        'capas/guardian/',
        'capas/guardiantracker/',
        'capas/barberflow/',
        'capas/tattooflow/',
        'capas/grillflow/',
      ];
      if (otherFlavorsCapas.some((p) => assetPath.includes(p))) {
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
