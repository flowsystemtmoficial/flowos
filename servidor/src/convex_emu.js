import express from 'express';
import { pool } from './db.js';
import { grillPool } from './db_grill.js';
import { exec } from 'child_process';
import util from 'util';
import jwt from 'jsonwebtoken';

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

const JWT_SECRET = process.env.JWT_SECRET || 'CHANGE_ME_IN_PRODUCTION';

// Helper: decodifica e verifica o JWT próprio (assinado com JWT_SECRET)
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
    const payload = jwt.verify(token, JWT_SECRET);
    return payload.email || null;
  } catch (e) {
    console.error('[Convex Emu] Falha ao verificar JWT:', e.message);
    return null;
  }
}

// Resolve o organization_slug do usuário GrillFlow a partir do JWT
// Retorna { email, orgSlug, role } ou null se não autenticado
async function getGrillUserFromRequest(req) {
  const flavor = req.headers['x-app-flavor'];

  // Admin FlowOS tem acesso a tudo sem org
  if (flavor === 'flowos') {
    return { email: 'admin@flowos.com', orgSlug: null, role: 'admin' };
  }

  const authHeader = req.headers['authorization'];
  if (!authHeader || !authHeader.startsWith('Bearer ')) return null;

  const token = authHeader.substring(7);
  let email = null;
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    email = payload.email;
  } catch (e) {
    console.error('[Grill Emu] Falha ao verificar JWT:', e.message);
    return null;
  }

  if (!email) return null;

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
    const result = await grillPool.query(
      'SELECT organization_slug, role FROM grill_users WHERE email = $1 LIMIT 1',
      [email]
    );
    if (result.rows.length === 0) return { email, orgSlug: null, role: null };
    return { email, orgSlug: result.rows[0].organization_slug, role: result.rows[0].role };
  } catch (err) {
    console.error('[Grill Emu] Erro ao buscar grill_user:', err.message);
    return null;
  }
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
      const ecosystem = args.ecosystem;
      const host = req.headers.host || '167.172.136.42:4000';
      const protocol = req.secure || req.headers['x-forwarded-proto'] === 'https' ? 'https' : 'http';
      const baseUrl = `${protocol}://${host}`;

      try {
        const result = await pool.query(
          'SELECT * FROM ecosystem_configs WHERE ecosystem = $1 LIMIT 1',
          [ecosystem]
        );
        if (result.rows.length > 0) {
          const row = result.rows[0];
          value = {
            _id: row.ecosystem,
            ecosystem: row.ecosystem,
            convexUrl: row.convex_url || baseUrl,
            googleMapsKey: row.google_maps_key || "AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA",
            logoUrl: row.logo_url,
            videoUrl: row.video_url,
            updatedAt: row.updated_at.getTime()
          };
        } else {
          value = {
            _id: ecosystem,
            ecosystem: ecosystem,
            convexUrl: baseUrl,
            googleMapsKey: "AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA",
            logoUrl: null,
            videoUrl: null,
            updatedAt: Date.now()
          };
        }
      } catch (e) {
        console.error('[Convex Emu] Erro ao buscar config:', e.message);
        value = {
          _id: ecosystem,
          ecosystem: ecosystem,
          convexUrl: baseUrl,
          googleMapsKey: "AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA",
          logoUrl: null,
          videoUrl: null,
          updatedAt: Date.now()
        };
      }
    } 
    else if (path === 'gt_tasks:list') {
      const result = await pool.query('SELECT * FROM gt_tasks ORDER BY created_at ASC');
      value = result.rows.map(row => toConvex(row));
    }
    else if (path === 'gt_expenses:list') {
      const result = await pool.query('SELECT * FROM gt_expenses ORDER BY date DESC, created_at DESC');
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

    // ── GRILL FLOW QUERIES ────────────────────────────────────────────────────
    else if (path === 'grill:getUserContext') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser) {
        return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      }

      if (grillUser.role === 'admin' && !grillUser.orgSlug) {
        value = {
          user: { email: grillUser.email, role: 'admin' },
          organization: null
        };
      } else if (!grillUser.orgSlug) {
        // Usuário Firebase existe mas ainda não tem org no GrillFlow
        value = { user: { email: grillUser.email, role: null }, organization: null };
      } else {
        const orgRes = await grillPool.query(
          'SELECT id, name, slug FROM organizations WHERE slug = $1 LIMIT 1',
          [grillUser.orgSlug]
        );
        const org = orgRes.rows[0] || null;
        value = {
          user: { email: grillUser.email, role: grillUser.role },
          organization: org ? { _id: org.id, name: org.name, slug: org.slug } : null
        };
      }
    }
    else if (path === 'grill:getTables') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: [] });
      const result = await grillPool.query(
        'SELECT * FROM grill_tables WHERE organization_slug = $1 ORDER BY table_number ASC',
        [grillUser.orgSlug]
      );
      value = result.rows.map(r => toConvex(r));
    }
    else if (path === 'grill:getActiveOrders') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: [] });
      const result = await grillPool.query(
        `SELECT o.* FROM grill_orders o
         INNER JOIN grill_tables t ON t.id = o.table_id
         WHERE t.organization_slug = $1
           AND o.status IN ('preparando', 'entregue')
         ORDER BY o.created_at ASC`,
        [grillUser.orgSlug]
      );
      // Inclui tableNumber no retorno para facilitar o agrupamento no Flutter
      const enriched = [];
      for (const row of result.rows) {
        const order = toConvex(row);
        const tableRes = await grillPool.query('SELECT table_number FROM grill_tables WHERE id = $1', [row.table_id]);
        order.tableNumber = tableRes.rows[0]?.table_number ?? null;
        enriched.push(order);
      }
      value = enriched;
    }
    else if (path === 'grill:getMenuItems') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: [] });
      const { categoria } = args || {};
      let query, params;
      if (categoria && categoria !== 'Todos') {
        query = 'SELECT * FROM grill_menu_items WHERE organization_slug = $1 AND categoria = $2 AND ativo = true ORDER BY nome ASC';
        params = [grillUser.orgSlug, categoria];
      } else {
        query = 'SELECT * FROM grill_menu_items WHERE organization_slug = $1 AND ativo = true ORDER BY categoria, nome ASC';
        params = [grillUser.orgSlug];
      }
      const result = await grillPool.query(query, params);
      value = result.rows.map(r => toConvex(r));
    }
    else if (path === 'grill:getMenuCategories') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: [] });
      
      // Garante a tabela
      await grillPool.query(`
        CREATE TABLE IF NOT EXISTS grill_menu_categories (
          id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
          organization_slug VARCHAR(255) NOT NULL,
          nome VARCHAR(255) NOT NULL,
          ativo BOOLEAN DEFAULT true,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW()
        )
      `);

      const { rows } = await grillPool.query(
        'SELECT * FROM grill_menu_categories WHERE organization_slug = $1 AND ativo = true ORDER BY nome ASC',
        [grillUser.orgSlug]
      );

      if (rows.length === 0) {
        // Se estiver vazia, migra as categorias existentes nos produtos para a nova tabela
        const distinctRes = await grillPool.query(
          'SELECT DISTINCT categoria FROM grill_menu_items WHERE organization_slug = $1 AND ativo = true ORDER BY categoria ASC',
          [grillUser.orgSlug]
        );
        for (const r of distinctRes.rows) {
          if (r.categoria) {
            await grillPool.query(
              'INSERT INTO grill_menu_categories (organization_slug, nome) VALUES ($1, $2)',
              [grillUser.orgSlug, r.categoria]
            );
          }
        }
        
        const retry = await grillPool.query(
          'SELECT * FROM grill_menu_categories WHERE organization_slug = $1 AND ativo = true ORDER BY nome ASC',
          [grillUser.orgSlug]
        );
        value = retry.rows.map(r => ({ _id: r.id, nome: r.nome }));
      } else {
        value = rows.map(r => ({ _id: r.id, nome: r.nome }));
      }
    }
    else if (path === 'grill:createMenuCategory') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.status(401).json({ status: 'error', errorMessage: 'Unauthorized' });
      const { nome } = args;
      await grillPool.query(
        'INSERT INTO grill_menu_categories (organization_slug, nome) VALUES ($1, $2)',
        [grillUser.orgSlug, nome]
      );
      value = null;
    }
    else if (path === 'grill:updateMenuCategory') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.status(401).json({ status: 'error', errorMessage: 'Unauthorized' });
      const { id, nome } = args;
      
      // Buscar nome antigo para atualizar os produtos
      const catRes = await grillPool.query('SELECT nome FROM grill_menu_categories WHERE id = $1 AND organization_slug = $2', [id, grillUser.orgSlug]);
      if (catRes.rows.length > 0) {
         const oldName = catRes.rows[0].nome;
         await grillPool.query('UPDATE grill_menu_categories SET nome = $1, updated_at = NOW() WHERE id = $2', [nome, id]);
         // Update items that had the old category name
         await grillPool.query('UPDATE grill_menu_items SET categoria = $1, updated_at = NOW() WHERE categoria = $2 AND organization_slug = $3', [nome, oldName, grillUser.orgSlug]);
      }
      value = null;
    }
    else if (path === 'grill:removeMenuCategory') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.status(401).json({ status: 'error', errorMessage: 'Unauthorized' });
      const { id } = args;
      await grillPool.query('DELETE FROM grill_menu_categories WHERE id = $1 AND organization_slug = $2', [id, grillUser.orgSlug]);
      value = null;
    }
    else if (path === 'grill:listOrganizations') {
      const { rows } = await grillPool.query('SELECT * FROM organizations ORDER BY created_at DESC');
      res.json({
        status: 'success',
        value: rows.map(r => ({
          _id: r.id,
          name: r.name,
          slug: r.slug,
          created_at: r.created_at
        }))
      });
    }
    else if (path === 'grill:getStrategicData') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: null });

      const result = await grillPool.query(
        `SELECT o.items, o.created_at
         FROM grill_orders o
         INNER JOIN grill_tables t ON t.id = o.table_id
         WHERE t.organization_slug = $1
           AND DATE(o.created_at AT TIME ZONE 'America/Sao_Paulo') = CURRENT_DATE`,
        [grillUser.orgSlug]
      );

      let totalRevenue = 0;
      let totalItems = 0;
      const salesByHour = Array(24).fill(0);
      let categoryCarnes = 0;
      let categoryBebidas = 0;
      let categoryExtras = 0;

      for (const row of result.rows) {
        let orderTotal = 0;
        const items = typeof row.items === 'string' ? JSON.parse(row.items) : row.items;
        
        for (const item of items) {
          const lineTotal = item.preco * item.qtd;
          orderTotal += lineTotal;
          totalItems += item.qtd;

          const nomeUpper = item.nome.toUpperCase();
          if (nomeUpper.includes("CERVEJA") || nomeUpper.includes("ÁGUA") || nomeUpper.includes("AGUA") || nomeUpper.includes("SUCO") || nomeUpper.includes("REFRI") || nomeUpper.includes("COCA") || nomeUpper.includes("GUARANÁ")) {
            categoryBebidas += lineTotal;
          } else if (nomeUpper.includes("PICANHA") || nomeUpper.includes("MAMINHA") || nomeUpper.includes("ALCATRA") || nomeUpper.includes("FRALDINHA") || nomeUpper.includes("CARNE") || nomeUpper.includes("COSTELA") || nomeUpper.includes("CHURRASCO") || nomeUpper.includes("CONTRA FILÉ") || nomeUpper.includes("BIFE")) {
            categoryCarnes += lineTotal;
          } else {
            categoryExtras += lineTotal;
          }
        }
        totalRevenue += orderTotal;

        const orderDate = new Date(row.created_at);
        const hour = orderDate.getHours();
        salesByHour[hour] += orderTotal;
      }

      const totalOrders = result.rows.length;
      const ticketMedio = totalOrders > 0 ? totalRevenue / totalOrders : 0;

      value = {
        totalRevenue,
        ticketMedio,
        customersServed: totalOrders,
        salesByHour,
        categories: {
          carnes: categoryCarnes,
          bebidas: categoryBebidas,
          extras: categoryExtras,
        }
      };
    }
    else if (path === 'grill:getEmployees') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: [] });
      const result = await grillPool.query(
        'SELECT * FROM grill_employees WHERE organization_slug = $1 ORDER BY nome ASC',
        [grillUser.orgSlug]
      );
      value = result.rows.map(r => toConvex(r));
    }
    else if (path === 'grill:getFinanceData') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'success', value: null });
      
      const { rows } = await grillPool.query(
        `SELECT type, amount, date, description, category, id 
         FROM grill_transactions 
         WHERE organization_slug = $1 
         ORDER BY date DESC`,
        [grillUser.orgSlug]
      );
      
      let totalRevenue = 0;
      let totalExpenses = 0;
      
      const today = new Date();
      const startOfMonth = new Date(today.getFullYear(), today.getMonth(), 1);
      
      const weekData = [0, 0, 0, 0, 0, 0, 0]; // Sun to Sat revenue
      const weekExpensesData = [0, 0, 0, 0, 0, 0, 0]; // Sun to Sat expenses
      const startOfWeek = new Date(today);
      startOfWeek.setDate(today.getDate() - today.getDay());
      startOfWeek.setHours(0, 0, 0, 0);

      const recentTransactions = [];

      for (const r of rows) {
        const txDate = new Date(r.date);
        recentTransactions.push({
           _id: r.id,
           type: r.type,
           amount: r.amount,
           description: r.description,
           category: r.category,
           date: txDate.getTime(),
        });

        if (txDate >= startOfMonth) {
           if (r.type === 'income') totalRevenue += r.amount;
           else if (r.type === 'expense') totalExpenses += r.amount;
        }

        if (txDate >= startOfWeek) {
           const day = txDate.getDay(); // 0 is Sunday
           // FlChart wants Mon(0)-Sun(6). Let's convert Sun=0..Sat=6 to Mon=0..Sun=6
           let convertedDay = day - 1;
           if (convertedDay < 0) convertedDay = 6;
           
           if (r.type === 'income') weekData[convertedDay] += r.amount;
           else if (r.type === 'expense') weekExpensesData[convertedDay] += r.amount;
        }
      }

      const balance = totalRevenue - totalExpenses;
      
      value = {
         balance,
         totalRevenue,
         totalExpenses,
         recentTransactions: recentTransactions.slice(0, 10),
         chart: {
            income: weekData,
            expenses: weekExpensesData
         }
      };
    }

    else if (path === 'grill:getCaixa') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });

      // Garante a tabela
      await grillPool.query(`
        CREATE TABLE IF NOT EXISTS grill_caixas (
          id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
          organization_slug VARCHAR(255) NOT NULL,
          status VARCHAR(50) NOT NULL,
          opened_by VARCHAR(255),
          opened_at TIMESTAMP,
          closed_at TIMESTAMP,
          initial_balance DECIMAL(10,2) DEFAULT 0,
          current_balance DECIMAL(10,2) DEFAULT 0
        )
      `);

      // Busca o caixa aberto atual
      const { rows } = await grillPool.query(
        'SELECT * FROM grill_caixas WHERE organization_slug = $1 AND status = $2 ORDER BY opened_at DESC LIMIT 1',
        [grillUser.orgSlug, 'aberto']
      );

      value = rows.length > 0 ? rows[0] : null;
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

    if (path === 'system:updateEcosystemVisuals') {
      const { ecosystem, logoUrl, videoUrl } = args;
      await pool.query(
        `INSERT INTO ecosystem_configs (ecosystem, logo_url, video_url, updated_at)
         VALUES ($1, $2, $3, NOW())
         ON CONFLICT (ecosystem) 
         DO UPDATE SET logo_url = $2, video_url = $3, updated_at = NOW()`,
        [ecosystem, logoUrl || null, videoUrl || null]
      );
      value = true;
    }
    else if (path === 'gt_clients:create') {
      const result = await pool.query(
        `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, token_identifier, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, 'active', $5, $6, NOW(), NOW())
         RETURNING id`,
        [args.name, args.document, args.email, args.phone, args.notes || '', args.tokenIdentifier || null]
      );
      value = result.rows[0].id;
    } 
    else if (path === 'api:createOrganization') {
      const email = getUserEmailFromRequest(req) || args.email;
      if (!email) {
        throw new Error("User email is required to create workspace");
      }
      // Verifica se já existe para evitar erro de unique constraint
      const check = await pool.query('SELECT id FROM gt_clients WHERE email = $1', [email]);
      if (check.rows.length > 0) {
        value = check.rows[0].id;
      } else {
        const result = await pool.query(
          `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, created_at, updated_at)
           VALUES (uuid_generate_v4(), $1, '', $2, '', 'active', '', NOW(), NOW())
           RETURNING id`,
          [args.name, email]
        );
        value = result.rows[0].id;
      }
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
    else if (path === 'gt_expenses:create') {
      const result = await pool.query(
        `INSERT INTO gt_expenses (id, description, amount, is_recurring, category, date, notes, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, NOW(), NOW())
         RETURNING id`,
        [args.description, args.amount, args.is_recurring || false, args.category, args.date || new Date().toISOString(), args.notes || '']
      );
      value = result.rows[0].id;
    }
    else if (path === 'gt_expenses:update') {
      await pool.query(
        `UPDATE gt_expenses 
         SET description = $1, amount = $2, is_recurring = $3, category = $4, updated_at = NOW()
         WHERE id = $5`,
        [args.description, args.amount, args.is_recurring || false, args.category, args.id]
      );
      value = args.id;
    }
    else if (path === 'gt_expenses:remove') {
      await pool.query('DELETE FROM gt_expenses WHERE id = $1', [args.id]);
      value = true;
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

    // ── GRILL FLOW MUTATIONS ──────────────────────────────────────────────────
    else if (path === 'grill:openTable') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { tableNumber, waiterName } = args;
      // Upsert: atualiza se já existe, cria se não existe
      const result = await grillPool.query(
        `INSERT INTO grill_tables (id, organization_slug, table_number, status, current_total, waiter_name, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, 'ocupada', 0, $3, NOW(), NOW())
         ON CONFLICT (organization_slug, table_number)
         DO UPDATE SET status = 'ocupada', waiter_name = COALESCE($3, grill_tables.waiter_name), updated_at = NOW()
         RETURNING id`,
        [grillUser.orgSlug, tableNumber, waiterName || null]
      );
      value = result.rows[0].id;
    }
    else if (path === 'grill:closeTable') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { tableNumber } = args;
      // Marca pedidos ativos como 'pago'
      await grillPool.query(
        `UPDATE grill_orders SET status = 'pago'
         WHERE table_id = (SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1)
           AND status IN ('preparando', 'entregue')`,
        [grillUser.orgSlug, tableNumber]
      );
      // Libera a mesa
      await grillPool.query(
        `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, updated_at = NOW()
         WHERE organization_slug = $1 AND table_number = $2`,
        [grillUser.orgSlug, tableNumber]
      );
      // Libera também as mesas que foram agrupadas a esta
      await grillPool.query(
        `UPDATE grill_tables SET status = 'livre', current_total = 0, waiter_name = NULL, updated_at = NOW()
         WHERE organization_slug = $1 AND status::text = $2`,
        [grillUser.orgSlug, 'agrupada_' + tableNumber]
      );
      value = true;
    }
    else if (path === 'grill:mergeTables') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { sourceTableNumber, targetTableNumber } = args;

      // Ensure target table exists (upsert)
      const targetRes = await grillPool.query(
        `INSERT INTO grill_tables (id, organization_slug, table_number, status, current_total, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, 'ocupada', 0, NOW(), NOW())
         ON CONFLICT (organization_slug, table_number)
         DO UPDATE SET status = 'ocupada', updated_at = NOW()
         RETURNING id`,
        [grillUser.orgSlug, targetTableNumber]
      );
      const targetId = targetRes.rows[0].id;

      // Get source table id and total
      const sourceRes = await grillPool.query(
        'SELECT id, current_total FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
        [grillUser.orgSlug, sourceTableNumber]
      );
      if (sourceRes.rows.length === 0) return res.json({ status: 'error', errorMessage: 'Mesa origem não encontrada' });
      const sourceId = sourceRes.rows[0].id;
      const sourceTotal = Number(sourceRes.rows[0].current_total) || 0;

      // Transfer orders to target
      await grillPool.query(
        `UPDATE grill_orders SET table_id = $1 WHERE table_id = $2 AND status IN ('preparando', 'entregue')`,
        [targetId, sourceId]
      );

      // Add total to target
      await grillPool.query(
        `UPDATE grill_tables SET current_total = current_total + $1, updated_at = NOW() WHERE id = $2`,
        [sourceTotal, targetId]
      );

      // Marca a mesa de origem como agrupada
      await grillPool.query(
        `UPDATE grill_tables SET status = $1, current_total = 0, waiter_name = NULL, updated_at = NOW() WHERE id = $2`,
        ['agrupada_' + targetTableNumber, sourceId]
      );

      value = true;
    }
    else if (path === 'grill:placeOrder') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { tableNumber, items } = args;
      // Busca o id da mesa
      const tableRes = await grillPool.query(
        'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
        [grillUser.orgSlug, tableNumber]
      );
      if (tableRes.rows.length === 0) return res.json({ status: 'error', errorMessage: 'Mesa não encontrada' });
      const tableId = tableRes.rows[0].id;
      // Insere o pedido
      const orderRes = await grillPool.query(
        `INSERT INTO grill_orders (id, table_id, items, status, created_at)
         VALUES (uuid_generate_v4(), $1, $2, 'preparando', NOW())
         RETURNING id`,
        [tableId, JSON.stringify(items)]
      );
      // Atualiza o total da mesa
      const total = items.reduce((sum, i) => sum + (i.preco * i.qtd), 0);
      await grillPool.query(
        `UPDATE grill_tables SET current_total = current_total + $1, updated_at = NOW() WHERE id = $2`,
        [total, tableId]
      );
      value = orderRes.rows[0].id;
    }
    else if (path === 'grill:removeOrderItem') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { tableNumber, itemName, itemPrice } = args;
      
      const tableRes = await grillPool.query(
        'SELECT id FROM grill_tables WHERE organization_slug = $1 AND table_number = $2 LIMIT 1',
        [grillUser.orgSlug, tableNumber]
      );
      if (tableRes.rows.length === 0) return res.json({ status: 'error', errorMessage: 'Mesa não encontrada' });
      const tableId = tableRes.rows[0].id;

      const ordersRes = await grillPool.query(
        `SELECT id, items FROM grill_orders WHERE table_id = $1 AND status IN ('preparando', 'entregue') ORDER BY created_at DESC`,
        [tableId]
      );

      let itemRemoved = false;
      for (const row of ordersRes.rows) {
        let items = typeof row.items === 'string' ? JSON.parse(row.items) : row.items;
        let foundIndex = items.findIndex(i => i.nome === itemName);
        
        if (foundIndex !== -1) {
          if (items[foundIndex].qtd > 1) {
            items[foundIndex].qtd -= 1;
          } else {
            items.splice(foundIndex, 1);
          }
          
          await grillPool.query(
            'UPDATE grill_orders SET items = $1 WHERE id = $2',
            [JSON.stringify(items), row.id]
          );
          itemRemoved = true;
          break;
        }
      }

      if (itemRemoved) {
        await grillPool.query(
          `UPDATE grill_tables SET current_total = GREATEST(current_total - $1, 0), updated_at = NOW() WHERE id = $2`,
          [itemPrice, tableId]
        );
      }
      value = true;
    }
    else if (path === 'grill:createMenuItem') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { nome, descricao, preco, categoria, imageUrl } = args;
      const result = await grillPool.query(
        `INSERT INTO grill_menu_items (id, organization_slug, nome, descricao, preco, categoria, image_url, ativo, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, true, NOW(), NOW())
         RETURNING id`,
        [grillUser.orgSlug, nome, descricao || null, preco, categoria, imageUrl || null]
      );
      value = result.rows[0].id;
    }
    else if (path === 'grill:updateMenuItem') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { id, nome, descricao, preco, categoria, imageUrl } = args;
      await grillPool.query(
        `UPDATE grill_menu_items SET nome = $1, descricao = $2, preco = $3, categoria = $4, image_url = $5, updated_at = NOW()
         WHERE id = $6 AND organization_slug = $7`,
        [nome, descricao || null, preco, categoria, imageUrl || null, id, grillUser.orgSlug]
      );
      value = id;
    }
    else if (path === 'grill:removeMenuItem') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      await grillPool.query(
        'DELETE FROM grill_menu_items WHERE id = $1 AND organization_slug = $2',
        [args.id, grillUser.orgSlug]
      );
      value = true;
    }
    else if (path === 'grill:createEmployee') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { nome, cargo, avatarUrl, corCargo } = args;
      const result = await grillPool.query(
        `INSERT INTO grill_employees (id, organization_slug, nome, cargo, ativo, avatar_url, cor_cargo, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, true, $4, $5, NOW(), NOW())
         RETURNING id`,
        [grillUser.orgSlug, nome, cargo, avatarUrl || null, corCargo || null]
      );
      value = result.rows[0].id;
    }
    else if (path === 'grill:editEmployee') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { id, nome, cargo, avatarUrl, corCargo } = args;
      await grillPool.query(
        `UPDATE grill_employees SET nome = $1, cargo = $2, avatar_url = $3, cor_cargo = $4, updated_at = NOW()
         WHERE id = $5 AND organization_slug = $6`,
        [nome, cargo, avatarUrl || null, corCargo || null, id, grillUser.orgSlug]
      );
      value = id;
    }
    else if (path === 'grill:removeEmployee') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      await grillPool.query(
        'DELETE FROM grill_employees WHERE id = $1 AND organization_slug = $2',
        [args.id, grillUser.orgSlug]
      );
      value = true;
    }
    else if (path === 'grill:toggleEmployeeStatus') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      await grillPool.query(
        `UPDATE grill_employees SET ativo = NOT ativo, updated_at = NOW()
         WHERE id = $1 AND organization_slug = $2`,
        [args.id, grillUser.orgSlug]
      );
      value = true;
    }
    else if (path === 'grill:createUser') {
      // Criação de usuário GrillFlow vinculado a uma org — uso admin
      const { email, organizationSlug, role, firebaseUid } = args;
      const result = await grillPool.query(
        `INSERT INTO grill_users (id, email, firebase_uid, organization_slug, role, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, NOW(), NOW())
         ON CONFLICT (email) DO UPDATE SET organization_slug = $3, role = $4, firebase_uid = COALESCE($2, grill_users.firebase_uid), updated_at = NOW()
         RETURNING id`,
        [email, firebaseUid || null, organizationSlug, role || 'employee']
      );
      value = result.rows[0].id;
    }
    else if (path === 'grill:createOrganization') {
      // Criação de organização restaurante — uso admin
      const { name, slug } = args;
      const result = await grillPool.query(
        `INSERT INTO organizations (id, name, slug, ecosystem, created_at)
         VALUES (uuid_generate_v4(), $1, $2, 'grill_flow', NOW())
         ON CONFLICT (slug) DO UPDATE SET name = $1
         RETURNING id`,
        [name, slug]
      );
      value = result.rows[0].id;
    }
    else if (path === 'grill:removeOrganization') {
      const { id } = args;
      const orgResult = await grillPool.query('DELETE FROM organizations WHERE id = $1 RETURNING slug', [id]);
      if (orgResult.rows.length > 0) {
        const slug = orgResult.rows[0].slug;
        // As tabelas de grill utilizam organization_slug como referência
        await grillPool.query('DELETE FROM grill_tables WHERE organization_slug = $1', [slug]);
        await grillPool.query('DELETE FROM grill_users WHERE organization_slug = $1', [slug]);
        await grillPool.query('DELETE FROM grill_menu_items WHERE organization_slug = $1', [slug]);
        await grillPool.query('DELETE FROM grill_employees WHERE organization_slug = $1', [slug]);
        await grillPool.query('DELETE FROM grill_transactions WHERE organization_slug = $1', [slug]);
      }
      value = true;
    }
    else if (path === 'grill:addTransaction') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { type, amount, description, category } = args;
      const result = await grillPool.query(
        `INSERT INTO grill_transactions (id, organization_slug, type, amount, description, category, date)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, NOW())
         RETURNING id`,
        [grillUser.orgSlug, type, amount, description, category || null]
      );
      value = result.rows[0].id;
    }

    else if (path === 'grill:abrirCaixa') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      const { openedBy, initialBalance } = args;

      // Garante a tabela
      await grillPool.query(`
        CREATE TABLE IF NOT EXISTS grill_caixas (
          id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
          organization_slug VARCHAR(255) NOT NULL,
          status VARCHAR(50) NOT NULL,
          opened_by VARCHAR(255),
          opened_at TIMESTAMP,
          closed_at TIMESTAMP,
          initial_balance DECIMAL(10,2) DEFAULT 0,
          current_balance DECIMAL(10,2) DEFAULT 0
        )
      `);

      const result = await grillPool.query(
        `INSERT INTO grill_caixas (id, organization_slug, status, opened_by, opened_at, initial_balance, current_balance)
         VALUES (uuid_generate_v4(), $1, 'aberto', $2, NOW(), $3, $3)
         RETURNING *`,
        [grillUser.orgSlug, openedBy, initialBalance || 0]
      );
      value = result.rows[0];
    }
    else if (path === 'grill:fecharCaixa') {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) return res.json({ status: 'error', errorMessage: 'Não autenticado' });
      
      const { id } = args;
      await grillPool.query(
        `UPDATE grill_caixas SET status = 'fechado', closed_at = NOW() WHERE id = $1 AND organization_slug = $2`,
        [id, grillUser.orgSlug]
      );
      value = true;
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
  
  if (path === 'adminAuth:createEmployeeAccount') {
    try {
      const grillUser = await getGrillUserFromRequest(req);
      if (!grillUser?.orgSlug) {
        return res.json({ status: 'error', errorMessage: 'Não autenticado ou organização não associada.' });
      }

      const { name, username, password } = args;
      if (!username || !password) {
        return res.json({ status: 'error', errorMessage: 'Usuário e senha são obrigatórios.' });
      }

      // 1. Gera o e-mail correspondente: username@orgSlug.com
      const email = `${username.toLowerCase().trim()}@${grillUser.orgSlug.toLowerCase()}.com`;

      // 2. Hash da senha usando bcrypt
      const bcrypt = (await import('bcrypt')).default;
      const BCRYPT_ROUNDS = 12;
      const passwordHash = await bcrypt.hash(password, BCRYPT_ROUNDS);

      // 3. Define a role correspondente no auth_users
      const roleInAuth = 'grill_garcom';

      // Checa se o email ou username já existe no auth_users
      const userExists = await pool.query(
        'SELECT id FROM auth_users WHERE email = $1 OR username = $2 LIMIT 1',
        [email, username.toLowerCase().trim()]
      );
      if (userExists.rows.length > 0) {
        return res.json({ status: 'error', errorMessage: 'Este usuário ou e-mail já está em uso.' });
      }

      const insertedAuth = await pool.query(
        `INSERT INTO auth_users (username, email, password_hash, role, app, organization_slug, created_by, needs_password_change, active)
         VALUES ($1, $2, $3, $4, 'grillflow', $5, $6, true, true)
         RETURNING id`,
        [
          username.toLowerCase().trim(),
          email,
          passwordHash,
          roleInAuth,
          grillUser.orgSlug,
          grillUser.email
        ]
      );
      const authUserId = insertedAuth.rows[0].id;

      // 4. Insere na tabela grill_users (db_grillflow)
      await grillPool.query(
        `INSERT INTO grill_users (id, email, firebase_uid, organization_slug, role, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, 'employee', NOW(), NOW())
         ON CONFLICT (email) DO UPDATE SET organization_slug = $3, role = 'employee', updated_at = NOW()`,
        [email, authUserId.toString(), grillUser.orgSlug]
      );

      console.log(`[Convex Emu] Employee Account created: ${username} / ${email} (Auth ID: ${authUserId})`);
      return res.json({ status: 'success', value: { uid: authUserId.toString() } });

    } catch (e) {
      console.error('[Convex Emu Error] createEmployeeAccount:', e.message);
      return res.json({ status: 'error', errorMessage: e.message });
    }
  }

  return res.json({ status: 'success', value: {} });
});

export default router;

