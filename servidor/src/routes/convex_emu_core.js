import { pool } from '../db.js';
import { grillPool } from '../db_grill.js';
import { barberPool } from '../db_barber.js';
import { exec } from 'child_process';
import jwt from 'jsonwebtoken';
import util from 'util';

export const execPromise = util.promisify(exec);
export { JWT_SECRET } from '../jwt_secrets.js';
import { JWT_SECRET } from '../jwt_secrets.js';

// Helper to convert DB objects to Convex-compatible format
// Helper to resolve base URL with correct HTTP/HTTPS protocol.
// PWA em HTTPS bloqueia Mixed Content se devolvermos http://IP.
export function getBaseUrl(req) {
  const host = String(req.get('host') || 'localhost:5000').toLowerCase();
  const isLocal =
    host.includes('localhost') ||
    host.startsWith('127.') ||
    host.startsWith('10.') ||
    host.startsWith('192.168.');

  if (
    host.includes('167.172.136.42') ||
    host.includes('api.fgaos.com.br') ||
    host.includes('fgaos.com.br') ||
    host.includes('vercel.app') ||
    host.includes('fightflow') ||
    host.includes('fitflow')
  ) {
    return 'https://api.fgaos.com.br';
  }

  if (isLocal) {
    const protocol = req.headers['x-forwarded-proto'] || req.protocol || 'http';
    return `${protocol}://${host}`;
  }

  return `https://${host.split(':')[0]}`;
}

export function toConvex(row) {
  if (!row) return null;
  const result = {};
  for (const key of Object.keys(row)) {
    const val = row[key];
    
    let targetKey = key;
    if (key === 'id') {
      targetKey = '_id';
    } else {
      targetKey = key.replace(/_([a-z])/g, (g) => g[1].toUpperCase());
    }

    if (val instanceof Date) {
      result[targetKey] = val.getTime();
    } else {
      result[targetKey] = val;
    }
  }
  return result;
}

// Helper: detect stops dynamically from points history
export function detectStops(points, maxTimestamp) {
  const stops = [];
  let stopStartPoint = null;
  let stopEndPoint = null;
  const MIN_STOP_DURATION_MS = 3 * 60 * 1000; // 3 minutos
  const limitTime = maxTimestamp || new Date().getTime();

  for (let i = 0; i < points.length; i++) {
    const p = points[i];
    const isStationary = p.speed <= 2 || !p.ignition;
    
    if (isStationary) {
      if (!stopStartPoint) {
        stopStartPoint = p;
      }
      stopEndPoint = p;
    } else {
      if (stopStartPoint && stopEndPoint) {
        const duration = stopEndPoint.timestamp.getTime() - stopStartPoint.timestamp.getTime();
        if (duration >= MIN_STOP_DURATION_MS) {
          stops.push({
            lat: stopStartPoint.latitude,
            lng: stopStartPoint.longitude,
            startTime: stopStartPoint.timestamp.getTime(),
            endTime: stopEndPoint.timestamp.getTime(),
            durationString: formatDuration(duration)
          });
        }
      }
      stopStartPoint = null;
      stopEndPoint = null;
    }
  }

  if (stopStartPoint && stopEndPoint) {
    const duration = limitTime - stopStartPoint.timestamp.getTime();
    const isEngineOff = !stopEndPoint.ignition;
    
    // Inclui a parada final/ativa se a duração for maior que 3 minutos, 
    // OU se o veículo foi desligado (estacionamento confirmado).
    if (duration >= MIN_STOP_DURATION_MS || isEngineOff) {
      stops.push({
        lat: stopStartPoint.latitude,
        lng: stopStartPoint.longitude,
        startTime: stopStartPoint.timestamp.getTime(),
        endTime: limitTime,
        durationString: formatDuration(duration)
      });
    }
  }

  return stops;
}

export function formatDuration(ms) {
  const mins = Math.round(ms / 60000);
  if (mins < 60) return `${mins} min`;
  const hours = Math.floor(mins / 60);
  const remainingMins = mins % 60;
  return remainingMins > 0 ? `${hours}h ${remainingMins}m` : `${hours}h`;
}

// Helper: decodifica e verifica o JWT próprio
export async function getUserEmailFromRequest(req) {
  let token = null;
  const authHeader = req.headers['authorization'];
  if (authHeader && authHeader.startsWith('Bearer ')) {
    token = authHeader.substring(7);
  } else if (req.body?.args?.token) {
    token = req.body.args.token;
  } else if (req.body?.token) {
    token = req.body.token;
  }

  console.log(`[Convex Emu Auth Debug] Path: ${req.body?.path}, AuthHeader: ${authHeader ? "Present" : "Missing"}, Token Found: ${token ? "Yes" : "No"}`);
  if (!token) {
    return null; // Sem token → não autenticado
  }
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    // Prioriza busca pelo sub (id) no banco de dados para refletir alterações de e-mail em tempo real
    if (payload.sub) {
      const res = await pool.query('SELECT email FROM auth_users WHERE id = $1 LIMIT 1', [payload.sub]);
      if (res.rows.length > 0) return res.rows[0].email;
    }
    // Fallback: Lê email diretamente do payload
    if (payload.email) return payload.email;
    return null;
  } catch (e) {
    console.error('[Convex Emu] Falha ao verificar JWT:', e.message);
    return null;
  }
}

// Resolve o organization_slug do usuário GrillFlow a partir do JWT
export async function getGrillUserFromRequest(req) {
  const authHeader = req.headers['authorization'];
  let email = null;

  if (authHeader && authHeader.startsWith('Bearer ')) {
    const token = authHeader.substring(7);
    try {
      const payload = jwt.verify(token, JWT_SECRET);
      email = payload.email || null;
    } catch (e) {
      console.error('[Grill Emu] Falha ao verificar JWT:', e.message);
      return null;
    }
  }

  if (!email) return null; // Sem email → não autenticado

  if (email === 'admin@flowos.com') {
    try {
      const orgRes = await grillPool.query('SELECT slug FROM organizations LIMIT 1');
      const fallbackSlug = orgRes.rows[0]?.slug || null;
      return { email, orgSlug: fallbackSlug, role: 'admin' };
    } catch (e) {
      return { email, orgSlug: null, role: 'admin' };
    }
  }

  try {
    const headerSlug = req.headers['x-org-slug'];
    const resolvedHeaderSlug =
      headerSlug && headerSlug !== 'grillflow' ? headerSlug : null;

    const authRes = await pool.query(
      'SELECT id, organization_slug, role, app, active FROM auth_users WHERE email = $1 LIMIT 1',
      [email]
    );
    const authRow = authRes.rows[0] || null;
    // Conta desativada perde o acesso na hora, sem esperar o token vencer.
    if (authRow?.active === false) return null;

    let accessRow = null;
    if (authRow?.id) {
      const accessRes = await pool.query(
        `SELECT organization_slug, role FROM user_app_access
         WHERE user_id = $1 AND app = 'grillflow' LIMIT 1`,
        [authRow.id]
      );
      accessRow = accessRes.rows[0] || null;
    }

    const result = await grillPool.query(
      'SELECT organization_slug, role FROM grill_users WHERE email = $1 LIMIT 1',
      [email]
    );

    const grillOrg = result.rows[0]?.organization_slug || null;
    const primaryRole = authRow?.role || null;
    const isPlatform = ['admin', 'flowos_admin', 'alinhamento_admin'].includes(primaryRole);
    const isGrillAccount = !!primaryRole?.startsWith('grill_') || authRow?.app === 'grillflow';

    // Conta de outro produto com acesso extra: valem o papel e a loja do acesso, não os da conta principal.
    if (!isPlatform && !isGrillAccount && accessRow) {
      return { email, orgSlug: accessRow.organization_slug || grillOrg, role: accessRow.role };
    }

    // organization_slug da conta principal só vale se ela for do restaurante (ou da plataforma):
    // nos outros produtos é o slug de outra empresa.
    let orgSlug =
      grillOrg ||
      (isPlatform || isGrillAccount ? authRow?.organization_slug || accessRow?.organization_slug : null) ||
      null;

    // X-Org-Slug é escolhido pelo cliente: só o admin da plataforma pode apontar para uma loja.
    if (!orgSlug && resolvedHeaderSlug) {
      let allowed = isPlatform;
      if (!allowed && authRow?.id) {
        const platformRes = await pool.query(
          `SELECT 1 FROM user_app_access
           WHERE user_id = $1 AND app IN ('flowos', 'alinhamento') AND role IN ('flowos_admin', 'alinhamento_admin')
           LIMIT 1`,
          [authRow.id]
        );
        allowed = platformRes.rows.length > 0;
      }
      if (allowed) orgSlug = resolvedHeaderSlug;
    }

    const authRole = primaryRole || accessRow?.role || null;
    const grillRole = result.rows[0]?.role || null;
    let role = authRole;
    if (!role || role === 'employee') {
      if (grillRole === 'admin') {
        role = 'grill_admin';
      } else if (grillRole && grillRole !== 'employee') {
        role = grillRole;
      }
    }
    if (authRole && (authRole.startsWith('grill_') || authRole === 'flowos_admin')) {
      role = authRole;
    }

    return { email, orgSlug, role };
  } catch (err) {
    console.error('[Grill Emu] Erro ao buscar grill_user:', err.message);
    return null;
  }
}

// Extrai o flavor do app a partir do JWT
export function getAppFlavorFromRequest(req) {
  const flavor = req.headers['x-app-flavor'];
  if (flavor) {
    if (flavor === 'barber') return 'barberflow';
    return flavor;
  }
  const authHeader = req.headers['authorization'];
  if (!authHeader || !authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.substring(7);
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    return payload.app || null;
  } catch { return null; }
}

// Helper: verifica se o usuário é admin do rastreador
export async function isTrackerAdmin(email) {
  if (!email) return false;
  if (email === 'admin@flowos.com') return true;
  try {
    const res = await pool.query('SELECT id, role FROM auth_users WHERE email = $1 LIMIT 1', [email]);
    if (res.rows.length > 0) {
      const { id: userId, role } = res.rows[0];

      // Cliente exclusivo do app tracker — nunca admin de frota
      if (role === 'tracker_client') return false;

      // Role primário é admin?
      if (role === 'tracker_admin' || role === 'flowos_admin') return true;

      // Verifica acesso extra para o app 'flowos'
      const extraRes = await pool.query(
        "SELECT 1 FROM user_app_access WHERE user_id = $1 AND app = 'flowos' LIMIT 1",
        [userId]
      );
      if (extraRes.rows.length > 0) return true;
    }
  } catch (e) {
    console.error('[Convex Emu] Erro ao verificar role do usuário:', e.message);
  }
  return false;
}

// Resolve o organization_id do usuário BarberFlow a partir do JWT
export async function getBarberUserFromRequest(req) {
  const authHeader = req.headers['authorization'];
  let email = null;

  if (authHeader && authHeader.startsWith('Bearer ')) {
    const token = authHeader.substring(7);
    try {
      const payload = jwt.verify(token, JWT_SECRET);
      email = payload.email || null;
    } catch (e) {
      console.error('[Barber Emu] Falha ao verificar JWT:', e.message);
      return null;
    }
  }

  if (!email) return null; // Sem email → não autenticado

  if (email === 'admin@flowos.com') {
    try {
      const orgRes = await barberPool.query('SELECT id, slug FROM organizations LIMIT 1');
      const fallbackOrg = orgRes.rows[0] || null;
      return { email, orgId: fallbackOrg?.id || null, orgSlug: fallbackOrg?.slug || null, role: 'admin' };
    } catch (e) {
      return { email, orgId: null, orgSlug: null, role: 'admin' };
    }
  }

  const token2 = authHeader.substring(7);
  let tokenRole = null;
  try {
    const payload2 = jwt.verify(token2, JWT_SECRET);
    tokenRole = payload2.role;
  } catch (_) {}

  // 1. Tenta buscar se o usuário possui registro e organização vinculada na tabela local
  try {
    const result = await barberPool.query(
      'SELECT id, organization_id, role FROM users WHERE email = $1 LIMIT 1',
      [email]
    );
    if (result.rows.length > 0) {
      const row = result.rows[0];
      const orgId = row.organization_id;
      if (orgId) {
        const orgRes = await barberPool.query('SELECT id, slug, name FROM organizations WHERE id = $1 LIMIT 1', [orgId]);
        const org = orgRes.rows[0] || null;
        return { email, orgId: orgId, orgSlug: org?.slug || null, orgName: org?.name || null, role: row.role || tokenRole };
      }
    }
  } catch (err) {
    console.error('[Barber Emu] Erro ao buscar organização do usuário:', err.message);
  }

  // 2. Se for administrador e não possuir organização vinculada, entra no fallback da primeira organização
  if (tokenRole === 'barber_admin' || tokenRole === 'flowos_admin') {
    try {
      const orgRes = await barberPool.query('SELECT id, slug, name FROM organizations LIMIT 1');
      const org = orgRes.rows[0] || null;
      return { email, orgId: org?.id || null, orgSlug: org?.slug || null, orgName: org?.name || null, role: tokenRole };
    } catch (e) {
      return { email, orgId: null, orgSlug: null, role: tokenRole };
    }
  }

  // 3. Usuário normal sem organização vinculada
  return { email, orgId: null, orgSlug: null, role: null };
}

// Coleta estatísticas em tempo real da VPS via comandos nativos do Linux
export async function getVpsMetrics() {
  const metrics = {
    uptime: '',
    cpu: { usedPercent: 0 },
    memory: { totalMb: 0, usedMb: 0, freeMb: 0, swapTotalMb: 0, swapUsedMb: 0 },
    disk: { size: '', used: '', avail: '', usePercent: 0 },
    pm2: [],
    tcpConnections: 0,
    timestamp: Date.now()
  };

  try {
    const { stdout: uptimeOut } = await execPromise('uptime');
    metrics.uptime = uptimeOut.trim();

    const { stdout: cpuOut } = await execPromise("top -bn1 | grep 'Cpu(s)'");
    const idleMatch = cpuOut.match(/(\d+\.?\d*)\s*id/);
    if (idleMatch) {
      metrics.cpu.usedPercent = Math.max(0, 100 - parseFloat(idleMatch[1]));
    }

    const { stdout: memOut } = await execPromise('free -m');
    const lines = memOut.split('\n');
    const memInfo = lines[1].split(/\s+/);
    if (memInfo.length >= 4) {
      metrics.memory.totalMb = parseInt(memInfo[1]);
      metrics.memory.usedMb = parseInt(memInfo[2]);
      metrics.memory.freeMb = parseInt(memInfo[3]);
    }
    if (lines[2]) {
      const swapInfo = lines[2].split(/\s+/);
      if (swapInfo.length >= 3) {
        metrics.memory.swapTotalMb = parseInt(swapInfo[1]);
        metrics.memory.swapUsedMb = parseInt(swapInfo[2]);
      }
    }

    const { stdout: diskOut } = await execPromise('df -h /');
    const diskLines = diskOut.trim().split('\n');
    if (diskLines[1]) {
      const diskInfo = diskLines[1].split(/\s+/);
      if (diskInfo.length >= 5) {
        metrics.disk.size = diskInfo[1];
        metrics.disk.used = diskInfo[2];
        metrics.disk.avail = diskInfo[3];
        metrics.disk.usePercent = parseInt(diskInfo[4].replace('%', ''));
      }
    }

    const { stdout: tcpOut } = await execPromise('ss -t -a state established | grep :5000 | wc -l');
    metrics.tcpConnections = parseInt(tcpOut.trim()) || 0;

    try {
      const { stdout: pm2Out } = await execPromise('pm2 jlist');
      const pm2Data = JSON.parse(pm2Out);
      metrics.pm2 = pm2Data.map(p => ({
        name: p.name,
        status: p.pm2_env.status,
        uptime: Math.round((Date.now() - p.pm2_env.pm_uptime) / 1000),
        restarts: p.pm2_env.restart_time,
        memory: Math.round(p.monit.memory / (1024 * 1024)), // MB
        cpu: p.monit.cpu
      }));
    } catch (_) {}
  } catch (e) {
    console.error('[VPS Metrics] Erro ao buscar métricas:', e.message);
  }

  return metrics;
}
