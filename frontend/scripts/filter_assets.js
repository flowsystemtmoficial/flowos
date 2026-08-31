const fs = require('fs');
const path = require('path');

const PUBSPEC_PATH = path.join(__dirname, '..', 'pubspec.yaml');
const BACKUP_PATH = path.join(__dirname, '..', 'pubspec.yaml.bak');

const flavor = process.argv[2];

if (!flavor) {
  console.error('Erro: informe o flavor como argumento (ex: node filter_assets.js tracker)');
  process.exit(1);
}

// Se o comando for 'restore', apenas restaura o backup e sai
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

// Cria backup do pubspec.yaml se ainda não existir
if (!fs.existsSync(BACKUP_PATH)) {
  fs.copyFileSync(PUBSPEC_PATH, BACKUP_PATH);
  console.log('Backup do pubspec.yaml criado.');
}

const pubspecContent = fs.readFileSync(PUBSPEC_PATH, 'utf8');
const lines = pubspecContent.split('\n');

let inAssetsSection = false;
const filteredLines = [];

// Regras de inclusão por flavor
const commonPatterns = ['fonts/', 'icons/', 'suporte/'];

const flavorPatterns = {
  // Sentinela GPS
  tracker: [
    'logos/sentinelagps/',
    'capas/guardian/',
    'capas/guardiantracker/',
    'MOTOS/',
    'abertura-sentinelaGPS.mp4'
  ],
  // BarberFlow / Agenda OS
  barberflow: [
    'logos/agendaos/',
    'capas/barberflow/',
    'capas/tattooflow/',
    'cortes/',
    'abertura-agendaOS.mp4',
    'flowos_login.mp4',
    'video_login.mp4'
  ],
  // GrillFlow
  grillflow: [
    'capas/grillflow/',
    'grillflow_login.mp4'
  ],
  // FGA OS Admin
  admin: [
    'logos/FGA OS/',
    'imagens/'
  ],
  // FitFlow (web: sem vídeos de outros apps; capas/ ampla é expandida abaixo)
  fitflow: [
    'capas/fitflow/',
    'images/'
  ]
};

const FITFLOW_EXCLUDED_CAPAS_DIRS = new Set([
  'guardian',
  'guardiantracker',
  'barberflow',
  'tattooflow',
  'grillflow',
]);

function expandFitflowCapasAssets() {
  const capasDir = path.join(__dirname, '..', 'assets', 'capas');
  const lines = [];

  if (!fs.existsSync(capasDir)) {
    return lines;
  }

  for (const entry of fs.readdirSync(capasDir)) {
    if (FITFLOW_EXCLUDED_CAPAS_DIRS.has(entry)) {
      continue;
    }

    const fullPath = path.join(capasDir, entry);
    const stat = fs.statSync(fullPath);

    if (stat.isFile()) {
      lines.push(`    - assets/capas/${entry}`);
    }
  }

  return lines;
}

// Aliases para compatibilidade de nomes
let activeFlavor = flavor.toLowerCase();
if (activeFlavor === 'barber' || activeFlavor === 'barberflow') {
  activeFlavor = 'barberflow';
} else if (activeFlavor === 'tracker' || activeFlavor === 'sentinelagps' || activeFlavor === 'sentinela') {
  activeFlavor = 'tracker';
} else if (activeFlavor === 'admin' || activeFlavor === 'flowos-admin') {
  activeFlavor = 'admin';
}

const patterns = flavorPatterns[activeFlavor] || [];

if (patterns.length === 0 && activeFlavor !== 'restore') {
  console.warn(`Aviso: flavor '${flavor}' desconhecido. Usando padrões comuns apenas.`);
}

console.log(`Filtrando assets para o flavor: ${activeFlavor}`);
console.log('Padrões ativos:', [...commonPatterns, ...patterns]);

for (let i = 0; i < lines.length; i++) {
  const line = lines[i];
  
  // Detecta se entramos na seção flutter: assets:
  if (line.trim() === 'assets:') {
    inAssetsSection = true;
    filteredLines.push(line);
    continue;
  }
  
  // Se sairmos da seção de assets (uma linha com menor endentação que não seja item de lista)
  if (inAssetsSection && line.length > 0 && !line.startsWith('    -') && !line.startsWith('  assets:') && line.trim().length > 0 && !line.startsWith(' ')) {
    inAssetsSection = false;
  }
  
  if (inAssetsSection && line.trim().startsWith('-')) {
    // É uma linha de asset. Vamos verificar se deve ser mantida.
    const assetPath = line.replace(/^\s*-\s*["']?/, '').replace(/["']?\s*$/, '');
    
    // Verifica se bate com algum padrão comum ou padrão do flavor
    const isCommon = commonPatterns.some(p => assetPath.includes(p));
    const isFlavorSpecific = patterns.some(p => assetPath.includes(p));
    
    // Se o flavor for fitflow e o padrão for 'capas/', precisamos garantir que NÃO inclua capas de outros flavors
    // como capas/guardian, capas/barberflow, capas/grillflow etc.
    let shouldKeep = isCommon || isFlavorSpecific;
    
    if (activeFlavor === 'fitflow' && assetPath.includes('capas/')) {
      const otherFlavorsCapas = ['capas/guardian/', 'capas/guardiantracker/', 'capas/barberflow/', 'capas/tattooflow/', 'capas/grillflow/'];
      const isOtherFlavorCapa = otherFlavorsCapas.some(p => assetPath.includes(p));
      if (assetPath === 'assets/capas/' || assetPath === 'assets/capas') {
        shouldKeep = false;
        for (const expandedLine of expandFitflowCapasAssets()) {
          filteredLines.push(expandedLine);
          console.log(`  [Mantido] ${expandedLine.trim().replace(/^- /, '')}`);
        }
        continue;
      }
      if (isOtherFlavorCapa) {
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
