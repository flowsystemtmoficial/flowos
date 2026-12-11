#!/usr/bin/env node

/**
 * AI-TEAM CLI - Motor da Fábrica de Software Multi-Agente A360
 * Responsável por:
 *  - Verificação de Contratos (Gate 1)
 *  - Verificação de Território (Zoning Guard)
 *  - Painel de Status de Slots e Milestones
 *  - Reconciliação de Zonas Neutras
 */

const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const ROOT_DIR = path.resolve(__dirname, '../..');
const SPECS_DIR = path.join(ROOT_DIR, 'specs', 'slots');

function logHeader(title) {
  console.log('\n' + '='.repeat(60));
  console.log(`🤖 AI-TEAM: ${title}`);
  console.log('='.repeat(60));
}

function getMilestonePath(milestone) {
  return path.join(SPECS_DIR, milestone);
}

function listSlots(milestone) {
  const mPath = getMilestonePath(milestone);
  if (!fs.existsSync(mPath)) return [];
  return fs.readdirSync(mPath, { withFileTypes: true })
    .filter(dirent => dirent.isDirectory() && dirent.name.startsWith('slot-'))
    .map(dirent => dirent.name);
}

function readSlotFile(milestone, slot, filename) {
  const filePath = path.join(getMilestonePath(milestone), slot, filename);
  return fs.existsSync(filePath) ? fs.readFileSync(filePath, 'utf8') : null;
}

// -------------------------------------------------------------
// COMANDO: status <milestone>
// -------------------------------------------------------------
function cmdStatus(milestone) {
  if (!milestone) {
    console.error('Uso: node cli.js status <milestone> (ex: M1)');
    process.exit(1);
  }

  logHeader(`Status do Milestone [${milestone}]`);
  const slots = listSlots(milestone);

  if (slots.length === 0) {
    console.log(`Nenhum slot encontrado em specs/slots/${milestone}`);
    return;
  }

  console.log('| Slot | Status | Depende de | Território |');
  console.log('| :--- | :--- | :--- | :--- |');

  for (const slot of slots) {
    const status = (readSlotFile(milestone, slot, 'STATUS.txt') || 'DRAFT').trim();
    const depends = (readSlotFile(milestone, slot, 'DEPENDS-ON.txt') || '-').trim();
    const territoryLines = (readSlotFile(milestone, slot, 'TERRITORY.txt') || '')
      .split('\n')
      .map(l => l.trim())
      .filter(l => l && !l.startsWith('#'));
    const territorySummary = territoryLines.length > 0 ? `${territoryLines.length} paths` : 'NÃO DEFINIDO';

    console.log(`| ${slot} | ${status} | ${depends} | ${territorySummary} |`);
  }
}

// -------------------------------------------------------------
// COMANDO: zoning <milestone> <slot>
// -------------------------------------------------------------
function cmdZoning(milestone, slot) {
  logHeader(`Zoning Check: ${milestone}/${slot}`);

  const territoryContent = readSlotFile(milestone, slot, 'TERRITORY.txt');
  if (!territoryContent) {
    console.error(`❌ ERRO: TERRITORY.txt não encontrado para o slot ${slot}`);
    process.exit(1);
  }

  const allowedPatterns = territoryContent
    .split('\n')
    .map(l => l.trim().replace(/\\/g, '/'))
    .filter(l => l && !l.startsWith('#'));

  // Obter arquivos alterados via git diff ou git status
  let changedFiles = [];
  try {
    const gitDiff = execSync('git diff --name-only HEAD', { encoding: 'utf8' });
    const gitUntracked = execSync('git ls-files --others --exclude-standard', { encoding: 'utf8' });
    changedFiles = [...gitDiff.split('\n'), ...gitUntracked.split('\n')]
      .map(f => f.trim().replace(/\\/g, '/'))
      .filter(Boolean);
  } catch (err) {
    console.warn('⚠️ Aviso: Falha ao rodar git diff. Verificando em modo local.');
  }

  // Se houver ARTIFACTS.md, extrair os arquivos listados
  const artifactsContent = readSlotFile(milestone, slot, 'ARTIFACTS.md');
  const targetFiles = [];

  if (artifactsContent) {
    const lines = artifactsContent.split('\n');
    for (const line of lines) {
      const match = line.match(/(?:`|\b)(frontend\/[^\s`]+|servidor\/[^\s`]+)(?:`|\b)/);
      if (match) {
        targetFiles.push(match[1].replace(/\\/g, '/'));
      }
    }
  }

  const filesToCheck = targetFiles.length > 0 ? targetFiles : changedFiles;
  const violations = [];

  for (const file of filesToCheck) {
    if (
      file.startsWith('specs/') ||
      file.startsWith('docs/') ||
      file.startsWith('.agents/') ||
      file.startsWith('scripts/ai-team/') ||
      file === '.ai-team.lock' ||
      file === 'a360.cmd' ||
      file === 'a360.ps1'
    ) continue;

    const isAllowed = allowedPatterns.some(pattern => {
      if (pattern.endsWith('/**')) {
        const prefix = pattern.slice(0, -3);
        return file.startsWith(prefix);
      }
      return file === pattern || file.startsWith(pattern);
    });

    if (!isAllowed) {
      violations.push(file);
    }
  }

  if (violations.length > 0) {
    console.error('❌ ZONING BREACH! Arquivos alterados fora do território permitido:');
    violations.forEach(v => console.error(`  - ⛔ ${v}`));
    process.exit(1);
  }

  console.log(`✅ ZONING VERDE: ${filesToCheck.length} arquivos validados e 100% contidos no território de [${slot}].`);
}

// -------------------------------------------------------------
// COMANDO: verify-contracts <milestone>
// -------------------------------------------------------------
function cmdVerifyContracts(milestone) {
  logHeader(`Gate 1 - Verificação de Contratos: [${milestone}]`);
  const slots = listSlots(milestone);

  if (slots.length === 0) {
    console.log(`Nenhum slot para validar em ${milestone}`);
    return;
  }

  let hasErrors = false;
  const territories = new Map();

  for (const slot of slots) {
    const contract = readSlotFile(milestone, slot, 'CONTRACT.md');
    const brief = readSlotFile(milestone, slot, 'BRIEF.md');
    const territory = readSlotFile(milestone, slot, 'TERRITORY.txt');

    if (!contract || contract.trim().length < 20) {
      console.error(`❌ [${slot}] CONTRACT.md ausente ou incompleto.`);
      hasErrors = true;
    }
    if (!brief || brief.trim().length < 20) {
      console.error(`❌ [${slot}] BRIEF.md ausente ou incompleto.`);
      hasErrors = true;
    }
    if (!territory || territory.trim().length === 0) {
      console.error(`❌ [${slot}] TERRITORY.txt não definido.`);
      hasErrors = true;
    } else {
      const paths = territory.split('\n').map(l => l.trim()).filter(l => l && !l.startsWith('#'));
      territories.set(slot, paths);
    }
  }

  // Verificar sobreposição de territórios entre slots
  const slotNames = Array.from(territories.keys());
  for (let i = 0; i < slotNames.length; i++) {
    for (let j = i + 1; j < slotNames.length; j++) {
      const s1 = slotNames[i];
      const s2 = slotNames[j];
      const p1 = territories.get(s1);
      const p2 = territories.get(s2);

      const intersection = p1.filter(path => p2.includes(path));
      if (intersection.length > 0) {
        console.error(`❌ CONFLITO DE TERRITÓRIO entre [${s1}] e [${s2}]:`);
        intersection.forEach(path => console.error(`  - 💥 ${path}`));
        hasErrors = true;
      }
    }
  }

  if (hasErrors) {
    console.error('\n⛔ GATE 1 REPROVADO: Corrija os contratos e territórios antes de liberar os Devs.');
    process.exit(1);
  }

  console.log('\n✅ GATE 1 APROVADO: Todos os contratos válidos e territórios disjuntos.');
}

// -------------------------------------------------------------
// COMANDO: lock / unlock / check-lock
// -------------------------------------------------------------
const LOCK_FILE = path.join(ROOT_DIR, '.ai-team.lock');

function cmdLock(milestone) {
  if (fs.existsSync(LOCK_FILE)) {
    try {
      const lockData = JSON.parse(fs.readFileSync(LOCK_FILE, 'utf8'));
      const ageMinutes = (Date.now() - lockData.timestamp) / (1000 * 60);
      if (ageMinutes < 30) {
        console.error(`❌ REPO BLOQUEADO: Outro processo está orquestrando [${lockData.milestone}] desde ${new Date(lockData.timestamp).toLocaleTimeString()} (${Math.round(ageMinutes)}m atrás).`);
        process.exit(1);
      }
      console.warn(`⚠️ Lock antigo detectado (>30m). Sobrescrevendo lock órfão.`);
    } catch (_) {}
  }
  const payload = {
    milestone: milestone || 'UNKNOWN',
    timestamp: Date.now(),
    pid: process.pid,
    mode: 'MODO_C_AUTONOMO'
  };
  fs.writeFileSync(LOCK_FILE, JSON.stringify(payload, null, 2), 'utf8');
  console.log(`🔒 LOCK ATIVADO para [${milestone}] (Modo C - Autônomo).`);
}

function cmdUnlock() {
  if (fs.existsSync(LOCK_FILE)) {
    fs.unlinkSync(LOCK_FILE);
    console.log(`🔓 LOCK LIBERADO. Repositório disponível.`);
  } else {
    console.log(`ℹ️ Repositório não estava bloqueado.`);
  }
}

// -------------------------------------------------------------
// COMANDO: scheduler <milestone>
// Agrupa slots em Waves lendo DEPENDS-ON.txt
// -------------------------------------------------------------
function cmdScheduler(milestone) {
  logHeader(`Scheduler de Waves: [${milestone}]`);
  const slots = listSlots(milestone);
  if (slots.length === 0) {
    console.log(`Nenhum slot encontrado para ${milestone}`);
    return;
  }

  const slotMap = new Map();
  for (const slot of slots) {
    const rawDepends = readSlotFile(milestone, slot, 'DEPENDS-ON.txt') || '';
    const depends = rawDepends
      .split('\n')
      .map(d => d.trim())
      .filter(d => d && !d.startsWith('#') && d !== '-');
    const status = (readSlotFile(milestone, slot, 'STATUS.txt') || 'DRAFT').trim();
    slotMap.set(slot, { depends, status });
  }

  // Agrupamento em Waves
  const waves = [];
  const resolved = new Set();

  let remaining = new Map(slotMap);
  let waveNum = 1;

  while (remaining.size > 0) {
    const currentWave = [];
    for (const [slot, data] of remaining.entries()) {
      const allDepsMet = data.depends.every(dep => resolved.has(dep));
      if (allDepsMet) {
        currentWave.push(slot);
      }
    }

    if (currentWave.length === 0) {
      console.error('❌ ERRO: Dependência circular detectada entre slots:', Array.from(remaining.keys()));
      process.exit(1);
    }

    waves.push({ wave: waveNum, slots: currentWave });
    currentWave.forEach(s => {
      resolved.add(s);
      remaining.delete(s);
    });
    waveNum++;
  }

  console.log(`Total de Waves calculadas: ${waves.length}\n`);
  waves.forEach(w => {
    console.log(`🌊 WAVE ${w.wave}:`);
    w.slots.forEach(s => {
      const info = slotMap.get(s);
      console.log(`  - [${s}] (Status: ${info.status})`);
    });
  });

  return waves;
}

// -------------------------------------------------------------
// MAIN ENTRYPOINT
// -------------------------------------------------------------
const [,, command, arg1, arg2] = process.argv;

switch (command) {
  case 'status':
    cmdStatus(arg1);
    break;
  case 'zoning':
    cmdZoning(arg1, arg2);
    break;
  case 'verify-contracts':
    cmdVerifyContracts(arg1);
    break;
  case 'lock':
    cmdLock(arg1);
    break;
  case 'unlock':
    cmdUnlock();
    break;
  case 'scheduler':
    cmdScheduler(arg1);
    break;
  default:
    console.log('AI-TEAM CLI - Comandos disponíveis:');
    console.log('  node cli.js status <milestone>');
    console.log('  node cli.js scheduler <milestone>');
    console.log('  node cli.js verify-contracts <milestone>');
    console.log('  node cli.js zoning <milestone> <slot>');
    console.log('  node cli.js lock <milestone>');
    console.log('  node cli.js unlock');
    break;
}
