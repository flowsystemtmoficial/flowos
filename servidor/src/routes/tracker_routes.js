import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, isTrackerAdmin, detectStops, execPromise } from './convex_emu_core.js';
import { registerImeiInTraccar } from '../traccar_commands.js';
import { generateFirstInstallationInvoice } from '../billing_helpers.js';
import { sendSmsGateway } from '../sms_helpers.js';
import {
  SENTINELA_CONTRACT_VERSION,
  SENTINELA_CONTRACT_CANONICAL_HASH,
  isValidContractAcceptance,
} from '../sentinela_contract.js';
import { requireFlowosAdmin } from '../fitflow_fga_billing_helpers.js';
import { DESIGN_ECOSYSTEMS, parseDesignSystem, serializeDesignSystem } from '../design_system.js';

function parseGtTaskDueAt(value) {
  if (value === null || value === '') return null;
  if (value === undefined) return null;
  if (typeof value === 'number' && Number.isFinite(value)) {
    const date = new Date(value);
    return Number.isNaN(date.getTime()) ? null : date;
  }
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : date;
}

async function getHistoryRetentionDays(vehicleId) {
  try {
    const res = await pool.query(
      `SELECT COALESCE(v.history_retention_days, c.history_retention_days, 7) AS days
       FROM gt_vehicles v
       LEFT JOIN gt_clients c ON v.client_id = c.id
       WHERE v.id = $1`,
      [vehicleId]
    );
    if (res.rows.length > 0) {
      return Math.max(1, Math.min(365, parseInt(res.rows[0].days, 10) || 7));
    }
  } catch (e) {
    console.warn('[Tracker] getHistoryRetentionDays fallback:', e.message);
  }
  return 7;
}

async function assertVehicleAccess(req, vehicleId) {
  const email = await getUserEmailFromRequest(req);
  if (!email) { const err = new Error('Não autenticado.'); err.statusCode = 401; throw err; }
  const isAdmin = await isTrackerAdmin(email);
  if (isAdmin) return email;
  const checkRes = await pool.query(
    `SELECT v.id FROM gt_vehicles v
     JOIN gt_clients c ON v.client_id = c.id
     WHERE v.id = $1 AND LOWER(c.email) = LOWER($2)`,
    [vehicleId, email]
  );
  if (checkRes.rows.length === 0) {
    const err = new Error('Não autorizado.');
    err.statusCode = 403;
    throw err;
  }
  return email;
}

export const trackerQueries = {
  'system:getVpsMetrics': async (req, args) => {
    // Importado e retornado dinamicamente
    const { getVpsMetrics } = await import('./convex_emu_core.js');
    return await getVpsMetrics();
  },

  'sentinela:saasReport': async (req) => {
    const email = await getUserEmailFromRequest(req);
    if (!email || !(await isTrackerAdmin(email))) {
      throw new Error('Não autorizado');
    }
    const qSafe = (sql, params = []) => pool.query(sql, params).then(r => r.rows).catch(() => []);

    const [
      clients,
      vehiclesStats,
      vehiclesList,
      invoicesByStatus,
      invoicesMonthly,
      installsByPlatform,
      errorsLast7d,
      recentErrors,
    ] = await Promise.all([
      qSafe(`SELECT id, name, email, phone, status, COALESCE(monthly_fee, 0)::float8 AS monthly_fee, created_at FROM gt_clients ORDER BY created_at DESC`),
      qSafe(`SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE ignition=TRUE)::int AS ignition_on, COUNT(*) FILTER (WHERE is_blocked=TRUE)::int AS blocked, COUNT(*) FILTER (WHERE last_update >= now() - interval '15 minutes')::int AS online_15m FROM gt_vehicles`),
      qSafe(`SELECT id, plate, model, brand, year, imei, ignition, is_blocked, status, client_email, last_update FROM gt_vehicles ORDER BY created_at DESC LIMIT 100`),
      qSafe(`SELECT status, COUNT(*)::int AS count, COALESCE(SUM(amount), 0)::float8 AS total_reais FROM gt_invoices GROUP BY status`),
      qSafe(`SELECT to_char(date_trunc('month', created_at), 'YYYY-MM') AS month, COUNT(*)::int AS count, COALESCE(SUM(CASE WHEN status IN ('paid','confirmed','received') THEN amount ELSE 0 END), 0)::float8 AS paid_reais, COALESCE(SUM(amount), 0)::float8 AS total_reais FROM gt_invoices WHERE created_at >= date_trunc('month', now()) - interval '5 months' GROUP BY 1 ORDER BY 1 ASC`),
      qSafe(`SELECT platform, COUNT(*)::int AS total FROM app_clients WHERE app_flavor IN ('tracker','sentinelagps','guardian_tracker') GROUP BY platform`),
      qSafe(`SELECT COUNT(*)::int AS total FROM app_error_logs WHERE app_flavor IN ('tracker','sentinelagps','guardian_tracker') AND created_at >= now() - interval '7 days'`),
      qSafe(`SELECT id, message, screen, platform, app_version, created_at FROM app_error_logs WHERE app_flavor IN ('tracker','sentinelagps','guardian_tracker') ORDER BY created_at DESC LIMIT 15`),
    ]);

    const activeClients = clients.filter(c => c.status === 'active').length;
    const mrr = Math.round(clients.filter(c => c.status === 'active').reduce((s, c) => s + Number(c.monthly_fee || 0), 0) * 100) / 100;

    return {
      generatedAt: new Date().toISOString(),
      summary: {
        totalClients: clients.length,
        activeClients,
        mrr,
        vehicles: vehiclesStats[0] || { total: 0, ignition_on: 0, blocked: 0, online_15m: 0 },
        invoicesByStatus,
        installsByPlatform,
        errorsLast7d: Number(errorsLast7d[0]?.total || 0),
      },
      invoicesMonthly,
      clients,
      vehicles: vehiclesList,
      recentErrors,
    };
  },

  'system:getConfigByEcosystem': async (req, args) => {
    const ecosystem = args.ecosystem;
    const keysToTry = ecosystem === 'fitflow' || ecosystem === 'fit_flow'
      ? ['fit_flow', 'fitflow']
      : [ecosystem];
    const host = req.headers.host || 'api.fgaos.com.br';
    const protocol = req.secure || req.headers['x-forwarded-proto'] === 'https' ? 'https' : 'http';
    const baseUrl = `${protocol}://${host}`;
    const envMapsKey = process.env.GOOGLE_MAPS_API_KEY || null;

    const buildConfig = (row) => ({
      _id: row?.ecosystem ?? ecosystem,
      ecosystem: row?.ecosystem ?? ecosystem,
      convexUrl: row?.convex_url || baseUrl,
      googleMapsKey: row?.google_maps_key || envMapsKey || null,
      logoUrl: row?.logo_url ?? null,
      displayName: row?.display_name ?? null,
      videoUrl: row?.video_url ?? null,
      primaryColor: row?.primary_color ?? null,
      monthlyPrice: row?.monthly_price != null ? parseFloat(row.monthly_price) : null,
      setupFee: row?.setup_fee != null ? parseFloat(row.setup_fee) : null,
      marginPercent: row?.margin_percent != null ? parseFloat(row.margin_percent) : null,
      agendaOsFeatures: row?.agenda_os_features ?? null,
      grillOsFeatures: row?.grill_os_features ?? null,
      designSystem: parseDesignSystem(row?.design_system),
      updatedAt: row?.updated_at ? row.updated_at.getTime() : Date.now(),
    });

    try {
      for (const key of keysToTry) {
        const result = await pool.query(
          'SELECT * FROM ecosystem_configs WHERE ecosystem = $1 LIMIT 1',
          [key]
        );
        if (result.rows.length > 0) {
          const config = buildConfig(result.rows[0]);
          if (!config.googleMapsKey) {
            console.warn(`[Config] googleMapsKey ausente para ecosystem=${key}. Configure ecosystem_configs ou GOOGLE_MAPS_API_KEY.`);
          }
          return config;
        }
      }
      const fallback = buildConfig(null);
      if (!fallback.googleMapsKey) {
        console.warn(`[Config] googleMapsKey ausente para ecosystem=${ecosystem}. Configure ecosystem_configs ou GOOGLE_MAPS_API_KEY.`);
      }
      return fallback;
    } catch (e) {
      console.error('[Convex Emu] Erro ao buscar config:', e.message);
      return buildConfig(null);
    }
  },

  'gt_tasks:list': async (req, args) => {
    let result;
    if (args.versionId) {
      result = await pool.query('SELECT * FROM gt_tasks WHERE version_id = $1 ORDER BY created_at ASC', [args.versionId]);
    } else if (args.productId) {
      result = await pool.query('SELECT * FROM gt_tasks WHERE product_id = $1 ORDER BY created_at ASC', [args.productId]);
    } else {
      result = await pool.query('SELECT * FROM gt_tasks ORDER BY created_at ASC');
    }
    return result.rows.map(row => toConvex(row));
  },

  'gt_tasks:get': async (req, args) => {
    if (!args.id) throw new Error('ID da tarefa é obrigatório.');
    const result = await pool.query('SELECT * FROM gt_tasks WHERE id = $1', [args.id]);
    if (result.rows.length === 0) return null;
    const task = toConvex(result.rows[0]);
    const sub = await pool.query(
      'SELECT * FROM gt_tasks WHERE parent_id = $1 ORDER BY created_at ASC',
      [args.id]
    );
    task.subtasks = sub.rows.map(row => toConvex(row));
    return task;
  },

  'gt_versions:list': async (req, args) => {
    const result = await pool.query(
      'SELECT * FROM gt_versions WHERE product_id = $1 ORDER BY created_at DESC',
      [args.productId]
    );
    return result.rows.map(row => toConvex(row));
  },

  'gt_expenses:list': async (req, args) => {
    let result;
    if (args.productId) {
      result = await pool.query('SELECT * FROM gt_expenses WHERE product_id = $1 ORDER BY date DESC, created_at DESC', [args.productId]);
    } else {
      result = await pool.query('SELECT * FROM gt_expenses ORDER BY date DESC, created_at DESC');
    }
    return result.rows.map(row => toConvex(row));
  },

  'gt_clients:list': async (req, args) => {
    try {
      // Auto-healing: Busca usuários tracker_user que não possuem correspondente em gt_clients
      const missingUsers = await pool.query(`
        SELECT email, username FROM auth_users 
        WHERE role = 'tracker_user' 
          AND email NOT IN (SELECT email FROM gt_clients)
      `);
      
      for (const u of missingUsers.rows) {
        const name = u.username ? (u.username.charAt(0).toUpperCase() + u.username.slice(1)) : u.email.split('@')[0];
        const tempDoc = `GT_${u.email.split('@')[0]}_${Math.floor(1000 + Math.random() * 9000)}`.substring(0, 20);
        const result = await pool.query(`
          INSERT INTO gt_clients (id, name, document, email, phone, status, notes, created_at, updated_at)
          VALUES (uuid_generate_v4(), $1, $2, $3, '', 'active', 'Auto-restored by system', NOW(), NOW())
          RETURNING id
        `, [name, tempDoc, u.email]);
        
        const newClientId = result.rows[0].id;
        try {
          await generateFirstInstallationInvoice(newClientId);
          console.log(`[Billing] Fatura de instalação gerada automaticamente para ${u.email} durante o restauro.`);
        } catch (genErr) {
          console.error('[Billing] Erro ao gerar fatura para restauro:', genErr.message);
        }
      }
    } catch (err) {
      console.error('[Convex Emu] Erro ao restaurar clientes em gt_clients:list:', err.message);
    }

    const result = await pool.query(`
      SELECT c.*,
             COALESCE(NULLIF(c.photo_url, ''), NULLIF(au.photo_url, '')) AS photo_url
        FROM gt_clients c
        LEFT JOIN auth_users au ON LOWER(au.email) = LOWER(c.email)
       WHERE (
               au.app = 'tracker'
               OR au.role IN ('tracker_user', 'tracker_admin')
               OR EXISTS (SELECT 1 FROM gt_vehicles v WHERE v.client_id = c.id)
             )
         AND COALESCE(LOWER(c.notes), '') NOT LIKE '%grillflow%'
       ORDER BY c.created_at DESC
    `);
    return result.rows.map(row => toConvex(row));
  },

  'gt_clients:get': async (req, args) => {
    const result = await pool.query(`
      SELECT c.*,
             COALESCE(NULLIF(c.photo_url, ''), NULLIF(au.photo_url, '')) AS photo_url
        FROM gt_clients c
        LEFT JOIN auth_users au ON LOWER(au.email) = LOWER(c.email)
       WHERE c.id = $1
    `, [args.id]);
    return toConvex(result.rows[0]);
  },

  'gt_clients:getLoggedClient': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return null;
    const result = await pool.query('SELECT * FROM gt_clients WHERE LOWER(email) = LOWER($1) LIMIT 1', [email]);
    return result.rows.length > 0 ? toConvex(result.rows[0]) : null;
  },

  'gt_commands:get': async (req, args) => {
    const result = await pool.query('SELECT * FROM gt_commands WHERE id = $1', [args.id]);
    return result.rows.length > 0 ? toConvex(result.rows[0]) : null;
  },

  'gt_commands:listByVehicle': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) { const err = new Error('Não autenticado.'); err.statusCode = 401; throw err; }

    const { vehicleId, limit = 5 } = args;
    if (!vehicleId) return [];

    const isAdmin = await isTrackerAdmin(email);
    if (!isAdmin) {
      const checkRes = await pool.query(
        `SELECT v.id FROM gt_vehicles v
         JOIN gt_clients c ON v.client_id = c.id
         WHERE v.id = $1 AND LOWER(c.email) = LOWER($2)`,
        [vehicleId, email]
      );
      if (checkRes.rows.length === 0) {
        const err = new Error('Não autorizado.');
        err.statusCode = 403;
        throw err;
      }
    }

    const result = await pool.query(
      `SELECT c.* FROM gt_commands c
       INNER JOIN gt_trackers t ON c.tracker_id = t.id
       WHERE t.vehicle_id = $1
       ORDER BY c.created_at DESC
       LIMIT $2`,
      [vehicleId, Math.min(limit, 20)]
    );
    return result.rows.map(row => toConvex(row));
  },

  'gt_vehicles:list': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) { const err = new Error('Não autenticado.'); err.statusCode = 401; throw err; }
    let result;
    
    const isAdmin = await isTrackerAdmin(email);
    if (isAdmin) {
      result = await pool.query('SELECT * FROM gt_vehicles ORDER BY created_at DESC');
    } else {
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
    return enriched;
  },

  'gt_trackers:list': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) { const err = new Error('Não autenticado.'); err.statusCode = 401; throw err; }
    let result;

    const isAdmin = await isTrackerAdmin(email);
    console.log(`[TrackingProvider] gt_trackers:list — email: ${email}, isAdmin: ${isAdmin}`);

    if (isAdmin) {
      result = await pool.query('SELECT * FROM gt_trackers ORDER BY created_at DESC');
    } else {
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
    return enriched;
  },

  'gt_alerts:list': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) { const err = new Error('Não autenticado.'); err.statusCode = 401; throw err; }
    let result;

    const isAdmin = await isTrackerAdmin(email);

    if (isAdmin) {
      result = await pool.query('SELECT * FROM gt_alerts ORDER BY created_at DESC LIMIT 100');
    } else {
      const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
      if (clientRes.rows.length > 0) {
        const clientId = clientRes.rows[0].id;
        result = await pool.query(
          `SELECT a.* FROM gt_alerts a
           INNER JOIN gt_vehicles v ON a.vehicle_id = v.id
           WHERE v.client_id = $1
           ORDER BY a.created_at DESC LIMIT 50`,
          [clientId]
        );
      } else {
        result = { rows: [] };
      }
    }
    return result.rows.map(row => toConvex(row));
  },

  'gt_trips:listByVehicle': async (req, args) => {
    const retentionDays = await getHistoryRetentionDays(args.vehicleId);
    const limitDate = new Date();
    limitDate.setDate(limitDate.getDate() - retentionDays);
    const result = await pool.query(
      'SELECT * FROM gt_trips WHERE vehicle_id = $1 AND start_time >= $2 ORDER BY start_time DESC',
      [args.vehicleId, limitDate]
    );
    return result.rows.map(row => toConvex(row));
  },

  'gt_trips:getTripRoute': async (req, args) => {
    const tripRes = await pool.query(
      'SELECT vehicle_id, start_time, end_time FROM gt_trips WHERE id = $1 LIMIT 1',
      [args.tripId]
    );
    if (tripRes.rows.length === 0) {
      return { route: [] };
    } else {
      const trip = tripRes.rows[0];
      const endTime = trip.end_time || new Date();
      const historyRes = await pool.query(
        `SELECT latitude, longitude, speed, timestamp 
         FROM gt_history_readable 
         WHERE vehicle_id = $1 AND timestamp >= $2 AND timestamp <= $3 
         ORDER BY timestamp ASC`,
        [trip.vehicle_id, trip.start_time, endTime]
      );
      return {
        route: historyRes.rows.map(row => toConvex(row))
      };
    }
  },

  'gt_history:getVehicleHistory': async (req, args) => {
    const { vehicleId, timestampRange } = args;
    if (!vehicleId || !timestampRange) {
      return [];
    } else {
      const retentionDays = await getHistoryRetentionDays(vehicleId);
      const limitDate = new Date();
      limitDate.setDate(limitDate.getDate() - retentionDays);
      let start = new Date(timestampRange.start);
      if (start < limitDate) {
        start = limitDate;
      }
      const end = new Date(timestampRange.end);
      const historyRes = await pool.query(
        `SELECT latitude, longitude, speed, timestamp 
         FROM gt_history_readable 
         WHERE vehicle_id = $1 AND timestamp >= $2 AND timestamp <= $3 
         ORDER BY timestamp ASC`,
        [vehicleId, start, end]
      );
      return historyRes.rows.map(row => toConvex(row));
    }
  },

  'gt_history:getVehicleStops': async (req, args) => {
    const { vehicleId, timestampRange } = args;
    if (!vehicleId || !timestampRange) {
      return [];
    } else {
      const retentionDays = await getHistoryRetentionDays(vehicleId);
      const limitDate = new Date();
      limitDate.setDate(limitDate.getDate() - retentionDays);
      let start = new Date(timestampRange.start);
      if (start < limitDate) {
        start = limitDate;
      }
      const end = new Date(timestampRange.end);
      const historyRes = await pool.query(
        `SELECT latitude, longitude, speed, ignition, timestamp 
         FROM gt_history_readable 
         WHERE vehicle_id = $1 AND timestamp >= $2 AND timestamp <= $3 
         ORDER BY timestamp ASC`,
        [vehicleId, start, end]
      );
      
      const points = historyRes.rows.map(row => ({
        latitude: parseFloat(row.latitude),
        longitude: parseFloat(row.longitude),
        speed: parseFloat(row.speed),
        ignition: row.ignition,
        timestamp: row.timestamp
      }));
      
      return detectStops(points, Math.min(end.getTime(), Date.now()));
    }
  },

  'gt_geofences:listByVehicle': async (req, args) => {
    const { vehicleId } = args;
    if (!vehicleId) return [];
    await assertVehicleAccess(req, vehicleId);
    const result = await pool.query(
      `SELECT id, vehicle_id, name, active, notify_enter, notify_exit, last_state, created_at, updated_at,
              ST_AsGeoJSON(geometry) AS geometry_json
       FROM gt_geofences
       WHERE vehicle_id = $1
       ORDER BY created_at DESC`,
      [vehicleId]
    );
    return result.rows.map(row => {
      const geo = row.geometry_json ? JSON.parse(row.geometry_json) : null;
      return {
        ...toConvex(row),
        geometry: geo,
      };
    });
  },
};

export const trackerMutations = {
  'gt_tasks:create': async (req, args) => {
    const dueAt = parseGtTaskDueAt(args.dueAt);
    const attachmentUrl = args.attachmentUrl ? String(args.attachmentUrl).trim() : null;
    const result = await pool.query(
      `INSERT INTO gt_tasks (id, title, description, status, priority, parent_id, product_id, version_id, due_at, attachment_url, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, $9, NOW(), NOW())
       RETURNING id`,
      [
        args.title,
        args.description || '',
        args.status || 'todo',
        args.priority || 'medium',
        args.parentId || null,
        args.productId || null,
        args.versionId || null,
        dueAt,
        attachmentUrl,
      ]
    );
    return result.rows[0].id;
  },

  'gt_tasks:update': async (req, args) => {
    if (!args.id) throw new Error('ID da tarefa é obrigatório.');
    if (!args.title || !String(args.title).trim()) throw new Error('Título da tarefa é obrigatório.');

    const dueAt = Object.prototype.hasOwnProperty.call(args, 'dueAt')
      ? parseGtTaskDueAt(args.dueAt)
      : undefined;

    const hasAttachment = Object.prototype.hasOwnProperty.call(args, 'attachmentUrl');
    const attachmentUrl = hasAttachment
      ? (args.attachmentUrl ? String(args.attachmentUrl).trim() : null)
      : undefined;

    await pool.query(
      `UPDATE gt_tasks
       SET title = $1,
           description = $2,
           priority = $3,
           product_id = $4,
           due_at = CASE WHEN $5::boolean THEN $6::timestamptz ELSE due_at END,
           attachment_url = CASE WHEN $7::boolean THEN $8 ELSE attachment_url END,
           updated_at = NOW()
       WHERE id = $9`,
      [
        String(args.title).trim(),
        args.description || '',
        args.priority || 'medium',
        args.productId || null,
        dueAt !== undefined,
        dueAt ?? null,
        hasAttachment,
        attachmentUrl ?? null,
        args.id,
      ]
    );
    return args.id;
  },

  'gt_versions:create': async (req, args) => {
    const result = await pool.query(
      `INSERT INTO gt_versions (id, product_id, version_name, release_title, release_notes, status, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, NOW(), NOW())
       RETURNING id`,
      [args.productId, args.versionName, args.releaseTitle, args.releaseNotes || '', args.status || 'planning']
    );
    return result.rows[0].id;
  },

  'gt_versions:remove': async (req, args) => {
    await pool.query('DELETE FROM gt_versions WHERE id = $1', [args.id]);
    return true;
  },

  'gt_expenses:create': async (req, args) => {
    const result = await pool.query(
      `INSERT INTO gt_expenses (id, description, amount, is_recurring, category, date, notes, product_id, quantity, metric, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, $9, NOW(), NOW())
       RETURNING id`,
      [args.description, args.amount, args.is_recurring || false, args.category, args.date || new Date().toISOString(), args.notes || '', args.productId || null, args.quantity || 1, args.metric || 'cac']
    );
    return result.rows[0].id;
  },

  'gt_expenses:update': async (req, args) => {
    await pool.query(
      `UPDATE gt_expenses 
       SET description = $1, amount = $2, is_recurring = $3, category = $4, quantity = $5, metric = $6, updated_at = NOW()
       WHERE id = $7`,
      [args.description, args.amount, args.is_recurring || false, args.category, args.quantity || 1, args.metric || 'cac', args.id]
    );
    return args.id;
  },

  'gt_expenses:remove': async (req, args) => {
    await pool.query('DELETE FROM gt_expenses WHERE id = $1', [args.id]);
    return true;
  },

  'gt_tasks:updateStatus': async (req, args) => {
    await pool.query(
      `UPDATE gt_tasks SET status = $1, updated_at = NOW() WHERE id = $2`,
      [args.status, args.id]
    );
    return true;
  },

  'gt_tasks:remove': async (req, args) => {
    await pool.query('DELETE FROM gt_tasks WHERE id = $1', [args.id]);
    return true;
  },

  'gt_vehicles:create': async (req, args) => {
    const { plate } = args;
    if (!plate) throw new Error('Placa do veículo é obrigatória.');

    // Validar se a placa já existe
    const plateCheck = await pool.query('SELECT id FROM gt_vehicles WHERE plate = $1 LIMIT 1', [plate.trim().toUpperCase()]);
    if (plateCheck.rows.length > 0) {
      const err = new Error('Esta placa de veículo já está cadastrada.');
      err.statusCode = 400;
      throw err;
    }

    const result = await pool.query(
      `INSERT INTO gt_vehicles (id, plate, brand, model, year, vehicle_type, status, tracking_status, client_id, color, image_url, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, 'active', 'offline', $6, $7, $8, NOW(), NOW())
       RETURNING id`,
      [plate.trim().toUpperCase(), args.brand, args.model, args.year, args.vehicleType, args.clientId, args.color || '', args.imageUrl || null]
    );
    const vehicleId = result.rows[0].id;

    if (args.trackerId) {
      await pool.query(
        `UPDATE gt_trackers SET vehicle_id = $1, lifecycle_status = 'instalado', updated_at = NOW() WHERE id = $2`,
        [vehicleId, args.trackerId]
      );
    }
    return vehicleId;
  },

  'gt_vehicles:updateByClient': async (req, args) => {
    const { plate, id } = args;
    if (!plate) throw new Error('Placa do veículo é obrigatória.');

    // Validar se a placa já existe em outro veículo
    const plateCheck = await pool.query(
      'SELECT id FROM gt_vehicles WHERE plate = $1 AND id <> $2 LIMIT 1',
      [plate.trim().toUpperCase(), id]
    );
    if (plateCheck.rows.length > 0) {
      const err = new Error('Esta placa de veículo já está cadastrada para outro veículo.');
      err.statusCode = 400;
      throw err;
    }

    await pool.query(
      `UPDATE gt_vehicles 
       SET plate = $1, brand = $2, model = $3, year = $4, color = $5, image_url = $6, updated_at = NOW()
       WHERE id = $7`,
      [plate.trim().toUpperCase(), args.brand, args.model, args.year, args.color, args.imageUrl || null, id]
    );
    return true;
  },

  'gt_vehicles:remove': async (req, args) => {
    const id = args?.id;
    if (!id) throw new Error('ID do veículo é obrigatório.');
    await pool.query(
      `UPDATE gt_trackers
       SET vehicle_id = NULL, lifecycle_status = 'estoque', updated_at = NOW()
       WHERE vehicle_id = $1`,
      [id]
    );
    await pool.query('DELETE FROM gt_vehicles WHERE id = $1', [id]);
    return true;
  },

  'gt_trackers:create': async (req, args) => {
    const result = await pool.query(
      `INSERT INTO gt_trackers (id, imei, model, manufacturer, sim_card, sim_operator, status, vehicle_id, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, 'offline', $6, NOW(), NOW())
       RETURNING id`,
      [args.imei, args.model, args.manufacturer || '', args.simCard || '', args.simOperator || '', args.vehicleId || null]
    );
    const newId = result.rows[0].id;
    // Sincroniza automaticamente com o Traccar em background
    registerImeiInTraccar(args.imei, `Rastreador ${args.imei}`).catch(err => {
      console.error(`[TrackingProvider] Erro ao registrar novo IMEI ${args.imei} no Traccar:`, err.message);
    });
    return newId;
  },

  'gt_trackers:unlinkVehicle': async (req, args) => {
    await pool.query(
      `UPDATE gt_trackers SET vehicle_id = NULL, lifecycle_status = 'estoque', updated_at = NOW() WHERE id = $1`,
      [args.id]
    );
    return true;
  },

  'gt_trackers:linkVehicle': async (req, args) => {
    const { id, vehicleId } = args;
    if (!id || !vehicleId) throw new Error('Parâmetros id e vehicleId são obrigatórios.');
    await pool.query(
      `UPDATE gt_trackers SET vehicle_id = $1, lifecycle_status = 'instalado', updated_at = NOW() WHERE id = $2`,
      [vehicleId, id]
    );
    return true;
  },

  'gt_trackers:setLifecycleStatus': async (req, args) => {
    const { id, lifecycleStatus } = args;
    const valid = ['estoque', 'configurado', 'instalado'];
    if (!id) throw new Error('Parâmetro id é obrigatório.');
    if (!valid.includes(lifecycleStatus)) {
      throw new Error(`Status inválido. Use: ${valid.join(', ')}`);
    }
    await pool.query(
      `UPDATE gt_trackers SET lifecycle_status = $1, updated_at = NOW() WHERE id = $2`,
      [lifecycleStatus, id]
    );
    return true;
  },

  'gt_trackers:update': async (req, args) => {
    const { id, imei, simCard, model } = args;
    if (!id || !imei || !simCard || !model) {
      throw new Error('Parâmetros id, imei, simCard e model são obrigatórios.');
    }

    // Validar se o IMEI alterado já pertence a outro dispositivo
    const checkRes = await pool.query('SELECT id FROM gt_trackers WHERE imei = $1 AND id <> $2', [imei, id]);
    if (checkRes.rows.length > 0) {
      throw new Error('Já existe outro rastreador cadastrado com este IMEI.');
    }

    await pool.query(
      `UPDATE gt_trackers 
       SET imei = $1, sim_card = $2, model = $3, updated_at = NOW() 
       WHERE id = $4`,
      [imei, simCard, model, id]
    );

    // Sincroniza automaticamente com o Traccar em background
    registerImeiInTraccar(imei, `Rastreador ${imei}`).catch(err => {
      console.error(`[TrackingProvider] Erro ao sincronizar update de IMEI ${imei} no Traccar:`, err.message);
    });

    return true;
  },

  'gt_alerts:acknowledge': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado.');
    
    const { id } = args;
    await pool.query(
      `UPDATE gt_alerts 
       SET acknowledged = true, acknowledged_at = NOW() 
       WHERE id = $1`,
      [id]
    );
    return true;
  },

  'gt_alerts:acknowledgeAll': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado.');
    
    const isAdmin = await isTrackerAdmin(email);
    if (isAdmin) {
      await pool.query(
        `UPDATE gt_alerts 
         SET acknowledged = true, acknowledged_at = NOW() 
         WHERE acknowledged = false`
      );
    } else {
      const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
      if (clientRes.rows.length > 0) {
        const clientId = clientRes.rows[0].id;
        await pool.query(
          `UPDATE gt_alerts 
           SET acknowledged = true, acknowledged_at = NOW()
           WHERE acknowledged = false AND vehicle_id IN (
             SELECT id FROM gt_vehicles WHERE client_id = $1
           )`,
          [clientId]
        );
      }
    }
    return true;
  },

  'gt_clients:setAccessStatus': async (req, args) => {
    const { clientId, blocked } = args || {};
    if (!clientId) throw new Error('ID do cliente é obrigatório.');
    const nextStatus = blocked ? 'blocked' : 'active';
    const nextActive = !blocked;
    const res = await pool.query(
      'UPDATE gt_clients SET status = $1, updated_at = NOW() WHERE id = $2 RETURNING *',
      [nextStatus, clientId]
    );
    if (!res.rows[0]) throw new Error('Cliente não encontrado.');
    const email = res.rows[0].email;
    if (email) {
      await pool.query('UPDATE auth_users SET active = $1 WHERE LOWER(email) = LOWER($2)', [nextActive, email]);
    }
    return toConvex(res.rows[0]);
  },

  'gt_clients:remove': async (req, args) => {
    await pool.query(
      `UPDATE gt_vehicles SET client_id = NULL, updated_at = NOW() WHERE client_id = $1`,
      [args.id]
    );
    await pool.query('DELETE FROM gt_clients WHERE id = $1', [args.id]);
    return true;
  },

  'gt_trackers:remove': async (req, args) => {
    await pool.query('DELETE FROM gt_commands WHERE tracker_id = $1', [args.id]);
    await pool.query('DELETE FROM gt_history WHERE tracker_id = $1', [args.id]);
    await pool.query('DELETE FROM gt_trips WHERE tracker_id = $1', [args.id]);
    await pool.query('DELETE FROM gt_alerts WHERE tracker_id = $1', [args.id]);
    await pool.query('DELETE FROM gt_trackers WHERE id = $1', [args.id]);
    return true;
  },

  'gt_commands:send': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) {
      const err = new Error('Não autenticado.');
      err.statusCode = 401;
      throw err;
    }

    const isAdmin = await isTrackerAdmin(email);
    if (!isAdmin) {
      const checkRes = await pool.query(
        `SELECT t.id 
         FROM gt_trackers t
         JOIN gt_vehicles v ON t.vehicle_id = v.id
         JOIN gt_clients c ON v.client_id = c.id
         WHERE t.id = $1 AND LOWER(c.email) = LOWER($2)`,
        [args.trackerId, email]
      );
      if (checkRes.rows.length === 0) {
        const err = new Error('Não autorizado a enviar comandos para este rastreador.');
        err.statusCode = 403;
        throw err;
      }
    }

    // Validação de segurança: Não permitir bloqueio se velocidade for superior a 20 km/h
    if (args.commandType === 'block_engine' || args.commandType === 'block_engine_force') {
      const trackerRes = await pool.query(
        `SELECT last_speed FROM gt_trackers WHERE id = $1`,
        [args.trackerId]
      );
      if (trackerRes.rows.length > 0) {
        const speed = trackerRes.rows[0].last_speed || 0;
        if (speed > 20) {
          const err = new Error('Erro de segurança: Não é possível bloquear o veículo em movimento acima de 20 km/h.');
          err.statusCode = 400;
          throw err;
        }
      }
    }

    if (args.commandType === 'block_engine' || args.commandType === 'unblock_engine') {
      await pool.query(
        `UPDATE gt_commands
         SET status = 'cancelled', error_message = 'Substituído por novo comando'
         WHERE tracker_id = $1
           AND command_type = $2
           AND status = 'pending'`,
        [args.trackerId, args.commandType]
      );
    }

    const result = await pool.query(
      `INSERT INTO gt_commands (id, tracker_id, command_type, payload, notes, status, sent_at, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, 'pending', NULL, NOW())
       RETURNING id`,
      [args.trackerId, args.commandType, args.payload || '', args.notes || '']
    );
    const commandId = result.rows[0].id;

    try {
      const trackerRes = await pool.query('SELECT imei FROM gt_trackers WHERE id = $1', [args.trackerId]);
      if (trackerRes.rows.length > 0) {
        const imei = trackerRes.rows[0].imei;
        const HTTP_PORT = process.env.HTTP_PORT || '4000';
        fetch(`http://127.0.0.1:${HTTP_PORT}/internal/traccar-send-command/${imei}`, { method: 'POST' })
          .catch(err => console.warn(`[Convex Emu] Aviso: falha no envio via Traccar para ${imei}:`, err.message));
      }
    } catch (err) {
      console.warn('[Convex Emu] Aviso: não foi possível acionar envio via Traccar:', err.message);
    }

    return commandId;
  },

  'gt_geofences:create': async (req, args) => {
    const { vehicleId, name, coordinates, notifyEnter = true, notifyExit = true } = args;
    if (!vehicleId || !name || !coordinates || coordinates.length < 3) {
      throw new Error('vehicleId, name e coordinates (mín. 3 pontos) são obrigatórios.');
    }
    await assertVehicleAccess(req, vehicleId);

    const ring = [...coordinates];
    const first = ring[0];
    const last = ring[ring.length - 1];
    if (first[0] !== last[0] || first[1] !== last[1]) {
      ring.push(first);
    }
    const wkt = `POLYGON((${ring.map(c => `${c[0]} ${c[1]}`).join(', ')}))`;

    const result = await pool.query(
      `INSERT INTO gt_geofences (id, vehicle_id, name, geometry, notify_enter, notify_exit, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, ST_SetSRID(ST_GeomFromText($3), 4326), $4, $5, NOW(), NOW())
       RETURNING id`,
      [vehicleId, name, wkt, notifyEnter, notifyExit]
    );
    return result.rows[0].id;
  },

  'gt_geofences:update': async (req, args) => {
    const { id, name, active, notifyEnter, notifyExit } = args;
    if (!id) throw new Error('id é obrigatório.');

    const geoRes = await pool.query('SELECT vehicle_id FROM gt_geofences WHERE id = $1', [id]);
    if (geoRes.rows.length === 0) throw new Error('Geofence não encontrada.');
    await assertVehicleAccess(req, geoRes.rows[0].vehicle_id);

    await pool.query(
      `UPDATE gt_geofences SET
        name = COALESCE($2, name),
        active = COALESCE($3, active),
        notify_enter = COALESCE($4, notify_enter),
        notify_exit = COALESCE($5, notify_exit),
        updated_at = NOW()
       WHERE id = $1`,
      [id, name ?? null, active ?? null, notifyEnter ?? null, notifyExit ?? null]
    );
    return true;
  },

  'gt_geofences:remove': async (req, args) => {
    if (!args.id) throw new Error('id é obrigatório.');
    const geoRes = await pool.query('SELECT vehicle_id FROM gt_geofences WHERE id = $1', [args.id]);
    if (geoRes.rows.length === 0) return true;
    await assertVehicleAccess(req, geoRes.rows[0].vehicle_id);
    await pool.query('DELETE FROM gt_geofences WHERE id = $1', [args.id]);
    return true;
  },

  'gt_vehicles:updateSpeedLimit': async (req, args) => {
    const { vehicleId, speedLimitKmh } = args;
    if (!vehicleId || speedLimitKmh == null) throw new Error('vehicleId e speedLimitKmh são obrigatórios.');
    await assertVehicleAccess(req, vehicleId);
    await pool.query(
      'UPDATE gt_vehicles SET speed_limit_kmh = $1, updated_at = NOW() WHERE id = $2',
      [Math.max(20, Math.min(300, parseInt(speedLimitKmh, 10))), vehicleId]
    );
    return true;
  },

  // Marca e preços de todas as infras: só admin da plataforma grava.
  'system:updateEcosystemVisuals': async (req, args) => {
    try {
      requireFlowosAdmin(req);
    } catch (e) {
      e.statusCode = 401;
      throw e;
    }
    const { ecosystem, logoUrl, videoUrl, primaryColor, monthlyPrice, setupFee, marginPercent, agendaOsFeatures, displayName } = args;
    // displayName só é gravado quando enviado (undefined mantém o atual; vazio limpa e volta ao padrão).
    const hasDisplayName = displayName !== undefined && displayName !== null;
    const cleanName = hasDisplayName ? String(displayName).trim().slice(0, 120) || null : null;
    await pool.query(
      `INSERT INTO ecosystem_configs (ecosystem, logo_url, video_url, primary_color, monthly_price, setup_fee, margin_percent, agenda_os_features, display_name, updated_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, NOW())
       ON CONFLICT (ecosystem)
       DO UPDATE SET logo_url = $2, video_url = $3, primary_color = $4, monthly_price = $5, setup_fee = $6, margin_percent = $7, agenda_os_features = $8,
         display_name = CASE WHEN $10::boolean THEN $9 ELSE ecosystem_configs.display_name END, updated_at = NOW()`,
      [
        ecosystem,
        logoUrl || null,
        videoUrl || null,
        primaryColor || null,
        monthlyPrice != null ? parseFloat(monthlyPrice) : 0.0,
        setupFee != null ? parseFloat(setupFee) : 0.0,
        marginPercent != null ? parseFloat(marginPercent) : 0.0,
        agendaOsFeatures || null,
        cleanName,
        hasDisplayName,
      ]
    );
    return true;
  },

  // Só grava a coluna design_system: logo, cor e preços da linha ficam como estão.
  'system:updateDesignSystem': async (req, args) => {
    try {
      requireFlowosAdmin(req);
    } catch (e) {
      e.statusCode = 401;
      throw e;
    }
    const { ecosystem, designSystem } = args;
    if (!DESIGN_ECOSYSTEMS.includes(ecosystem)) {
      const err = new Error('Infra sem Design System.');
      err.statusCode = 400;
      throw err;
    }
    await pool.query(
      `INSERT INTO ecosystem_configs (ecosystem, design_system, updated_at)
       VALUES ($1, $2, NOW())
       ON CONFLICT (ecosystem) DO UPDATE SET design_system = $2, updated_at = NOW()`,
      [ecosystem, serializeDesignSystem(designSystem)]
    );
    return true;
  },

  'gt_sms:sendCommand': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) { const err = new Error('Não autenticado.'); err.statusCode = 401; throw err; }

    const { trackerId, text } = args;
    if (!trackerId || !text) {
      throw new Error('Parâmetros trackerId e text são obrigatórios.');
    }

    // 1. Busca os dados do rastreador (principalmente o sim_card)
    const trackerRes = await pool.query('SELECT sim_card FROM gt_trackers WHERE id = $1', [trackerId]);
    if (trackerRes.rows.length === 0) {
      throw new Error('Rastreador não encontrado.');
    }
    const tracker = trackerRes.rows[0];
    const phone = tracker.sim_card;
    if (!phone) {
      throw new Error('Este rastreador não possui um Chip SIM cadastrado para receber SMS.');
    }

    // 2. Valida autorização do usuário para o veículo
    const isAdmin = await isTrackerAdmin(email);
    if (!isAdmin) {
      const checkRes = await pool.query(
        `SELECT t.id 
         FROM gt_trackers t
         JOIN gt_vehicles v ON t.vehicle_id = v.id
         JOIN gt_clients c ON v.client_id = c.id
         WHERE t.id = $1 AND LOWER(c.email) = LOWER($2)`,
        [trackerId, email]
      );
      if (checkRes.rows.length === 0) {
        const err = new Error('Não autorizado a enviar comandos para este rastreador.');
        err.statusCode = 403;
        throw err;
      }
    }

    // 3. Dispara o SMS via helper unificado
    try {
      const resData = await sendSmsGateway(phone, text);
      return { success: true, gatewayResponse: resData };
    } catch (err) {
      console.error('[SMS Service] Erro ao disparar SMS pelo gateway:', err.message);
      throw new Error(`Falha ao disparar SMS pelo gateway: ${err.message}`);
    }
  },

  'gt_clients:create': async (req, args) => {
    const { name, email, phone, document, notes } = args;
    if (!email) throw new Error('Email é obrigatório para cadastrar cliente.');

    // Verifica se já existe
    const exists = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
    if (exists.rows.length > 0) {
      return exists.rows[0].id;
    }

    const finalDoc = document && document.trim() !== '' ? document.trim() : `GT_${email.split('@')[0]}_${Math.floor(1000 + Math.random() * 9000)}`.substring(0, 20);

    const result = await pool.query(
      `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, 'active', $5, NOW(), NOW())
       RETURNING id`,
      [name, finalDoc, email, phone || '', notes || '']
    );

    const newClientId = result.rows[0].id;
    try {
      await generateFirstInstallationInvoice(newClientId);
      console.log(`[Billing] Fatura de instalação automática gerada para ${email}`);
    } catch (genErr) {
      console.error('[Billing] Erro ao gerar fatura de instalação para gt_clients:create:', genErr.message);
    }
    return newClientId;
  },

  'gt_clients:acceptContract': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) {
      const err = new Error('Não autorizado.');
      err.statusCode = 401;
      throw err;
    }
    const { version, document, contractTextHash } = args;
    const resolvedVersion = version || SENTINELA_CONTRACT_VERSION;
    if (!isValidContractAcceptance(resolvedVersion, contractTextHash)) {
      throw new Error('Versão ou hash do contrato inválido. Atualize o aplicativo e tente novamente.');
    }

    const ip = req.headers['x-forwarded-for'] || req.socket.remoteAddress || req.ip || '0.0.0.0';
    const userAgent = req.headers['user-agent'] || 'Desconhecido';

    const checkClient = await pool.query('SELECT id, document FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
    if (checkClient.rows.length === 0) {
      throw new Error('Cliente correspondente ao usuário logado não encontrado.');
    }

    const currentDoc = checkClient.rows[0].document;

    let updateDocQuery = '';
    const queryParams = [
      resolvedVersion,
      SENTINELA_CONTRACT_CANONICAL_HASH,
      ip,
      userAgent,
      email,
    ];

    if (document && document.trim() !== '' && (!currentDoc || currentDoc.startsWith('GT_'))) {
      updateDocQuery = ', document = $6';
      queryParams.push(document.trim());
    }

    const queryStr = `
      UPDATE gt_clients
      SET contract_accepted_at = NOW(),
          contract_version = $1,
          contract_text_hash = $2,
          contract_ip_address = $3,
          contract_user_agent = $4,
          updated_at = NOW()
          ${updateDocQuery}
      WHERE email = $5
      RETURNING *
    `;

    const result = await pool.query(queryStr, queryParams);
    return toConvex(result.rows[0]);
  },

  'system:restartVpsService': async (req, args) => {
    try {
      const { stdout } = await execPromise('pm2 restart server');
      return { success: true, stdout };
    } catch (err) {
      return { success: false, error: err.message };
    }
  }
};
