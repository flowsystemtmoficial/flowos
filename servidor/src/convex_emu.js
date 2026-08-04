import express from 'express';
import { pool } from './db.js';
import { exec } from 'child_process';
import util from 'util';

const execPromise = util.promisify(exec);
const router = express.Router();

// Helper to convert DB objects (id, camelCase etc.) to Convex-compatible format (_id, timestamps)
function toConvex(row, prefix = '') {
  if (!row) return null;
  const result = {};
  for (const key of Object.keys(row)) {
    const val = row[key];
    
    // Converte id para _id
    if (key === 'id') {
      result['_id'] = val;
    } 
    // Converte datas para timestamps (ms)
    else if (val instanceof Date) {
      result[key] = val.getTime();
    }
    // Converte snake_case para camelCase
    else {
      const camelKey = key.replace(/_([a-z])/g, (g) => g[1].toUpperCase());
      result[camelKey] = val;
    }
  }
  return result;
}

// Helper para decodificar e ler o email do usuário do Firebase ID Token JWT
function getUserEmailFromRequest(req) {
  // Se a requisição vem do painel administrativo (FlowOS Admin), ignora qualquer restrição de cliente
  const flavor = req.headers['x-app-flavor'];
  if (flavor === 'flowos') {
    return 'admin@flowos.com';
  }

  const authHeader = req.headers['authorization'];
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return null;
  }
  const token = authHeader.substring(7);
  try {
    const parts = token.split('.');
    if (parts.length === 3) {
      const payload = JSON.parse(Buffer.from(parts[1], 'base64').toString('utf-8'));
      return payload.email;
    }
  } catch (e) {
    console.error('[Convex Emu] Falha ao decodificar JWT:', e.message);
  }
  return null;
}

// Coleta estatísticas em tempo real da VPS via comandos nativos do Linux
async function getVpsMetrics() {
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
    // 1. Uptime
    const { stdout: uptimeOut } = await execPromise('uptime');
    metrics.uptime = uptimeOut.trim();

    // 2. Uso de CPU
    const { stdout: cpuOut } = await execPromise("top -bn1 | grep 'Cpu(s)'");
    const idleMatch = cpuOut.match(/(\d+\.?\d*)\s*id/);
    if (idleMatch) {
      metrics.cpu.usedPercent = Math.max(0, 100 - parseFloat(idleMatch[1]));
    }

    // 3. Uso de Memória (free -m)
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

    // 4. Espaço em Disco (df -h /)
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

    // 5. Conexões TCP ativas na porta 5000 do J16
    const { stdout: tcpOut } = await execPromise('ss -t -a state established | grep :5000 | wc -l');
    metrics.tcpConnections = parseInt(tcpOut.trim()) || 0;

    // 6. Processos PM2 ativos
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
    } catch (_) {
      // Ignora erro se PM2 não estiver configurado
    }
  } catch (e) {
    console.error('[VPS Metrics] Erro ao buscar métricas:', e.message);
  }

  return metrics;
}

// ── 1. ROTA DE QUERIES ────────────────────────────────────────────────────────
router.post('/query', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Query: ${path}`, args);

  try {
    let value = null;

    if (path === 'system:getVpsMetrics') {
      value = await getVpsMetrics();
    }
    else if (path === 'system:getConfigByEcosystem') {
      // Determina a URL dinâmica com base no host da requisição (local ou VPS)
      const host = req.headers.host || '167.172.136.42:4000';
      const protocol = req.secure || req.headers['x-forwarded-proto'] === 'https' ? 'https' : 'http';
      const baseUrl = `${protocol}://${host}`;
      value = {
        _id: "config_system",
        ecosystem: args.ecosystem,
        convexUrl: baseUrl,
        googleMapsKey: "AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA",
        notes: "Configuração redirecionada para PostgreSQL local",
        updatedAt: Date.now()
      };
    } 
    else if (path === 'gt_tasks:list') {
      const result = await pool.query('SELECT * FROM gt_tasks ORDER BY created_at ASC');
      value = result.rows.map(row => toConvex(row));
    }
    else if (path === 'gt_clients:list') {
      const result = await pool.query('SELECT * FROM gt_clients ORDER BY created_at DESC');
      value = result.rows.map(row => toConvex(row));
    } 
    else if (path === 'gt_clients:get') {
      const result = await pool.query('SELECT * FROM gt_clients WHERE id = $1', [args.id]);
      value = toConvex(result.rows[0]);
    } 
    else if (path === 'gt_vehicles:list') {
      const email = getUserEmailFromRequest(req) || 'admin@flowos.com';
      let result;
      
      if (email === 'admin@flowos.com' || email.includes('admin')) {
        result = await pool.query('SELECT * FROM gt_vehicles ORDER BY created_at DESC');
      } else {
        // Multi-tenant: Busca apenas veículos do cliente autenticado
        const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
        if (clientRes.rows.length > 0) {
          const clientId = clientRes.rows[0].id;
          result = await pool.query('SELECT * FROM gt_vehicles WHERE client_id = $1 ORDER BY created_at DESC', [clientId]);
        } else {
          result = { rows: [] };
        }
      }

      const enriched = [];
      for (const row of result.rows) {
        const vehicle = toConvex(row);
        if (row.client_id) {
          const clientRes = await pool.query('SELECT * FROM gt_clients WHERE id = $1', [row.client_id]);
          vehicle.client = toConvex(clientRes.rows[0]);
        } else {
          vehicle.client = null;
        }
        enriched.push(vehicle);
      }
      value = enriched;
    } 
    else if (path === 'gt_trackers:list') {
      const email = getUserEmailFromRequest(req) || 'admin@flowos.com';
      let result;

      if (email === 'admin@flowos.com' || email.includes('admin')) {
        result = await pool.query('SELECT * FROM gt_trackers ORDER BY created_at DESC');
      } else {
        // Multi-tenant: Busca apenas rastreadores dos veículos do cliente autenticado
        const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
        if (clientRes.rows.length > 0) {
          const clientId = clientRes.rows[0].id;
          result = await pool.query(
            `SELECT t.* FROM gt_trackers t
             INNER JOIN gt_vehicles v ON t.vehicle_id = v.id
             WHERE v.client_id = $1
             ORDER BY t.created_at DESC`,
            [clientId]
          );
        } else {
          result = { rows: [] };
        }
      }

      const enriched = [];
      for (const row of result.rows) {
        const tracker = toConvex(row);
        if (row.vehicle_id) {
          const vehicleRes = await pool.query('SELECT * FROM gt_vehicles WHERE id = $1', [row.vehicle_id]);
          const vehicle = toConvex(vehicleRes.rows[0]);
          if (vehicle && vehicleRes.rows[0].client_id) {
            const clientRes = await pool.query('SELECT * FROM gt_clients WHERE id = $1', [vehicleRes.rows[0].client_id]);
            vehicle.client = toConvex(clientRes.rows[0]);
          }
          tracker.vehicle = vehicle;
        } else {
          tracker.vehicle = null;
        }
        enriched.push(tracker);
      }
      value = enriched;
    }
    else if (path === 'api:getUserContext') {
      const email = getUserEmailFromRequest(req) || 'admin@flowos.com';
      console.log(`[Convex Emu] Context requested for: ${email}`);

      if (email === 'admin@flowos.com' || email.includes('admin')) {
        value = {
          user: {
            _id: "00000000-0000-0000-0000-000000000000",
            name: "System Admin",
            email: email,
            role: "Admin",
            needsPasswordChange: false
          },
          organization: {
            _id: "00000000-0000-0000-0000-000000000001",
            name: "FlowOS Corporation",
            slug: "flowos"
          }
        };
      } else {
        const clientRes = await pool.query('SELECT * FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
        if (clientRes.rows.length > 0) {
          const client = clientRes.rows[0];
          value = {
            user: {
              _id: client.id,
              name: client.name,
              email: client.email,
              role: "Client",
              needsPasswordChange: false
            },
            organization: {
              _id: "client_org_id",
              name: client.name,
              slug: client.id
            }
          };
        } else {
          value = {
            user: {
              _id: "fallback_client_id",
              name: "Client",
              email: email,
              role: "Client",
              needsPasswordChange: false
            },
            organization: null
          };
        }
      }
    }

    return res.json({ status: 'success', value });

  } catch (err) {
    console.error(`[Convex Emu Error] Query ${path}:`, err.message);
    return res.json({ status: 'error', errorMessage: err.message });
  }
});

// ── 2. ROTA DE MUTATIONS ──────────────────────────────────────────────────────
router.post('/mutation', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Mutation: ${path}`, args);

  try {
    let value = null;

    if (path === 'gt_clients:create') {
      const result = await pool.query(
        `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, token_identifier, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, 'active', $5, $6, NOW(), NOW())
         RETURNING id`,
        [args.name, args.document, args.email, args.phone, args.notes || '', args.tokenIdentifier || null]
      );
      value = result.rows[0].id;
    } 
    else if (path === 'gt_tasks:create') {
      const result = await pool.query(
        `INSERT INTO gt_tasks (id, title, description, status, priority, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, NOW(), NOW())
         RETURNING id`,
        [args.title, args.description || '', args.status || 'todo', args.priority || 'medium']
      );
      value = result.rows[0].id;
    }
    else if (path === 'gt_tasks:updateStatus') {
      await pool.query(
        `UPDATE gt_tasks SET status = $1, updated_at = NOW() WHERE id = $2`,
        [args.status, args.id]
      );
      value = true;
    }
    else if (path === 'gt_tasks:remove') {
      await pool.query('DELETE FROM gt_tasks WHERE id = $1', [args.id]);
      value = true;
    }
    else if (path === 'gt_vehicles:create') {
      const result = await pool.query(
        `INSERT INTO gt_vehicles (id, plate, brand, model, year, vehicle_type, status, tracking_status, client_id, color, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, 'active', 'offline', $6, $7, NOW(), NOW())
         RETURNING id`,
        [args.plate, args.brand, args.model, args.year, args.vehicleType, args.clientId, args.color || '']
      );
      value = result.rows[0].id;

      // Se passou trackerId, faz o vínculo
      if (args.trackerId) {
        await pool.query(
          `UPDATE gt_trackers SET vehicle_id = $1, updated_at = NOW() WHERE id = $2`,
          [value, args.trackerId]
        );
      }
    } 
    else if (path === 'gt_trackers:create') {
      const result = await pool.query(
        `INSERT INTO gt_trackers (id, imei, model, manufacturer, sim_card, sim_operator, status, vehicle_id, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, 'offline', $6, NOW(), NOW())
         RETURNING id`,
        [args.imei, args.model, args.manufacturer || '', args.simCard || '', args.simOperator || '', args.vehicleId || null]
      );
      value = result.rows[0].id;
    } 
    else if (path === 'gt_trackers:unlinkVehicle') {
      await pool.query(
        `UPDATE gt_trackers SET vehicle_id = NULL, updated_at = NOW() WHERE id = $1`,
        [args.id]
      );
      value = true;
    } 
    else if (path === 'gt_clients:remove') {
      // Limpa os veículos associados ao cliente para evitar violações de chave estrangeira
      await pool.query(
        `UPDATE gt_vehicles SET client_id = NULL, updated_at = NOW() WHERE client_id = $1`,
        [args.id]
      );
      await pool.query('DELETE FROM gt_clients WHERE id = $1', [args.id]);
      value = true;
    }
    else if (path === 'gt_trackers:remove') {
      // Limpa histórico, alertas, comandos e viagens vinculados ao rastreador antes de deletar
      await pool.query('DELETE FROM gt_commands WHERE tracker_id = $1', [args.id]);
      await pool.query('DELETE FROM gt_history WHERE tracker_id = $1', [args.id]);
      await pool.query('DELETE FROM gt_trips WHERE tracker_id = $1', [args.id]);
      await pool.query('DELETE FROM gt_alerts WHERE tracker_id = $1', [args.id]);
      await pool.query('DELETE FROM gt_trackers WHERE id = $1', [args.id]);
      value = true;
    }
    else if (path === 'gt_commands:send') {
      const result = await pool.query(
        `INSERT INTO gt_commands (id, tracker_id, command_type, payload, status, sent_at, created_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, 'pending', NOW(), NOW())
         RETURNING id`,
        [args.trackerId, args.commandType, args.payload || '']
      );
      value = result.rows[0].id;
    }
    else if (path === 'system:restartVpsService') {
      try {
        const { stdout } = await execPromise('pm2 restart server');
        value = { success: true, stdout };
      } catch (err) {
        value = { success: false, error: err.message };
      }
    }

    return res.json({ status: 'success', value });

  } catch (err) {
    console.error(`[Convex Emu Error] Mutation ${path}:`, err.message);
    return res.json({ status: 'error', errorMessage: err.message });
  }
});

// ── 3. ROTA DE ACTIONS ────────────────────────────────────────────────────────
router.post('/action', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Action: ${path}`, args);
  return res.json({ status: 'success', value: {} });
});

export default router;
