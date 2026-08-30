// ============================================================
// db.js — Pool de Conexão PostgreSQL para o Sentinela GPS
// FlowOS — Servidor TCP J16
// ============================================================
import pg from 'pg';
import dotenv from 'dotenv';
import admin from 'firebase-admin';
import { emitTrackerUpdate } from './tracker_sse.js';

dotenv.config();

const { Pool } = pg;

// Pool de conexão com o db_guardian
// Reutiliza conexões de forma eficiente — ideal para alta frequência de pings
const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL,
  max: parseInt(process.env.DB_POOL_MAX || '20'),
  idleTimeoutMillis: parseInt(process.env.DB_POOL_IDLE_TIMEOUT || '30000'),
  connectionTimeoutMillis: parseInt(process.env.DB_POOL_CONNECTION_TIMEOUT || '2000'),
});

// Inicialização automática das tabelas adicionais do FGAOS
pool.query(`
  CREATE TABLE IF NOT EXISTS fga_user_permissions (
      email VARCHAR(255) PRIMARY KEY,
      allowed_product_ids TEXT[] NOT NULL DEFAULT '{}',
      has_vps_monitor BOOLEAN NOT NULL DEFAULT false,
      has_marketing BOOLEAN NOT NULL DEFAULT false,
      has_planning BOOLEAN NOT NULL DEFAULT true,
      has_full_admin BOOLEAN NOT NULL DEFAULT false,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
  );
  ALTER TABLE fga_user_permissions ADD COLUMN IF NOT EXISTS has_planning BOOLEAN NOT NULL DEFAULT true;
`).then(() => {
  console.log('[DB] ✅ Tabela fga_user_permissions garantida.');
}).catch((err) => {
  console.error('[DB] ❌ Erro ao criar tabela fga_user_permissions:', err.message);
});

pool.on('error', (err) => {
  console.error('[DB] Unexpected error on idle client:', err.message);
});

pool.on('connect', () => {
  console.log('[DB] New connection established to db_guardian');
});

// ── Planejamento FGA (FlowOS) ──────────────────────────────────────────────────

/**
 * Retorna os dados do planejamento da FGA.
 */
export async function getPlanningDataPg() {
  try {
    const res = await pool.query(`SELECT state_data FROM flowos_planning WHERE id = 1`);
    if (res.rows.length > 0) {
      return res.rows[0].state_data;
    }
    // Retorna o formato base se não existir
    return { items: [], purpose: '', vision: '', pillars: '' };
  } catch (err) {
    console.error('[DB] getPlanningDataPg error:', err.message);
    throw err;
  }
}

/**
 * Salva (ou atualiza) os dados de planejamento da FGA.
 */
export async function savePlanningDataPg(jsonData) {
  try {
    await pool.query(
      `INSERT INTO flowos_planning (id, state_data, updated_at)
       VALUES (1, $1, NOW())
       ON CONFLICT (id) DO UPDATE SET
         state_data = EXCLUDED.state_data,
         updated_at = NOW()`,
      [jsonData]
    );
    return { success: true };
  } catch (err) {
    console.error('[DB] savePlanningDataPg error:', err.message);
    throw err;
  }
}

// ── Funções de Alto Nível ─────────────────────────────────────────────────────

async function insertAlert(client, { vehicleId, trackerId, alertType, severity, message, latitude, longitude, speed }) {
  await client.query(
    `INSERT INTO gt_alerts (
      id, vehicle_id, tracker_id, alert_type, severity, message,
      latitude, longitude, speed, acknowledged, created_at
    ) VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, false, NOW())`,
    [vehicleId, trackerId, alertType, severity, message, latitude, longitude, speed]
  );
  sendPushNotification(vehicleId, message, message);
}

async function checkSpeedAlert(client, vehicleId, trackerId, speed, latitude, longitude) {
  if (!vehicleId || speed <= 0) return;
  const limitRes = await client.query(
    'SELECT speed_limit_kmh FROM gt_vehicles WHERE id = $1',
    [vehicleId]
  );
  const speedLimit = limitRes.rows[0]?.speed_limit_kmh ?? 120;
  if (speed <= speedLimit) return;

  const recentRes = await client.query(
    `SELECT id FROM gt_alerts
     WHERE vehicle_id = $1 AND alert_type = 'speed_exceeded'
       AND created_at > NOW() - INTERVAL '5 minutes'
     LIMIT 1`,
    [vehicleId]
  );
  if (recentRes.rows.length > 0) return;

  const message = `Velocidade excessiva: ${Math.round(speed)} km/h (limite ${speedLimit} km/h)`;
  await insertAlert(client, {
    vehicleId, trackerId,
    alertType: 'speed_exceeded',
    severity: 'warning',
    message, latitude, longitude, speed,
  });
  console.log(`[Alerts] ⚡ Alerta de velocidade para veículo ${vehicleId}: ${speed} km/h`);
}

async function checkGeofencesPg(client, vehicleId, trackerId, latitude, longitude, speed) {
  if (!vehicleId) return;
  const fencesRes = await client.query(
    `SELECT id, name, notify_enter, notify_exit, last_state
     FROM gt_geofences
     WHERE vehicle_id = $1 AND active = true`,
    [vehicleId]
  );
  if (fencesRes.rows.length === 0) return;

  for (const fence of fencesRes.rows) {
    const insideRes = await client.query(
      `SELECT ST_Contains(geometry, ST_SetSRID(ST_MakePoint($1, $2), 4326)) AS inside
       FROM gt_geofences WHERE id = $3`,
      [longitude, latitude, fence.id]
    );
    const isInside = insideRes.rows[0]?.inside === true;
    const prevState = fence.last_state || 'unknown';
    const newState = isInside ? 'inside' : 'outside';

    if (prevState !== 'unknown' && prevState !== newState) {
      if (newState === 'inside' && fence.notify_enter) {
        const msg = `Entrada na área "${fence.name}"`;
        await insertAlert(client, {
          vehicleId, trackerId,
          alertType: 'geofence_enter',
          severity: 'info',
          message: msg, latitude, longitude, speed,
        });
      } else if (newState === 'outside' && fence.notify_exit) {
        const msg = `Saída da área "${fence.name}"`;
        await insertAlert(client, {
          vehicleId, trackerId,
          alertType: 'geofence_exit',
          severity: 'warning',
          message: msg, latitude, longitude, speed,
        });
      }
    }

    if (prevState !== newState) {
      await client.query(
        'UPDATE gt_geofences SET last_state = $1, updated_at = NOW() WHERE id = $2',
        [newState, fence.id]
      );
    }
  }
}

/**
 * Envia uma notificação push via FCM para o tópico do veículo.
 */
export async function sendPushNotification(vehicleId, title, body) {
  try {
    if (!admin.apps || admin.apps.length === 0) {
      console.warn('[FCM] ⚠️ Tentativa de envio de push, mas o Firebase Admin não está inicializado.');
      return;
    }

    const message = {
      notification: {
        title: title,
        body: body,
      },
      topic: `vehicle_${vehicleId}`,
      android: {
        notification: {
          sound: 'default',
          clickAction: 'FLUTTER_NOTIFICATION_CLICK',
        },
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
          },
        },
      },
    };

    const response = await admin.messaging().send(message);
    console.log(`[FCM] 📲 Push enviado para o tópico vehicle_${vehicleId}: ${response}`);
  } catch (err) {
    console.error(`[FCM] ❌ Erro ao enviar push para o veículo ${vehicleId}:`, err.message);
  }
}

/**
 * Reporta posição de um rastreador.
 * Atualiza o status do tracker e insere no histórico via função PostGIS.
 * 
 * @returns {{ success: boolean, trackerId?: string, vehicleId?: string, reason?: string }}
 */
export async function reportPositionPg(imei, latitude, longitude, speed, ignition, batteryLevel, signalStrength, gpsTime = null) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');

    // 1. Busca o tracker pelo IMEI
    const trackerResult = await client.query(
      `SELECT id, vehicle_id, last_latitude, last_longitude, last_ignition
       FROM gt_trackers
       WHERE imei = $1
       LIMIT 1`,
      [imei]
    );

    if (trackerResult.rows.length === 0) {
      await client.query('ROLLBACK');
      return { success: false, reason: 'Tracker not found' };
    }

    const tracker = trackerResult.rows[0];
    const trackerId = tracker.id;
    const vehicleId = tracker.vehicle_id;
    const now = new Date();
    const pingTime = gpsTime ? new Date(gpsTime) : now;

    // Detecção de mudança de ignição e gravação de alertas
    const prevIgnition = tracker.last_ignition;
    if (vehicleId && prevIgnition !== null && prevIgnition !== undefined && prevIgnition !== ignition) {
      const alertType = ignition ? 'ignition_on' : 'ignition_off';
      const severity = 'info';
      const message = ignition ? 'Moto Ligada 🔑' : 'Moto Desligada 🛡️';

      await client.query(
        `INSERT INTO gt_alerts (
          id, vehicle_id, tracker_id, alert_type, severity, message,
          latitude, longitude, speed, acknowledged, created_at
        ) VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, false, NOW())`,
        [vehicleId, trackerId, alertType, severity, message, latitude, longitude, speed]
      );

      console.log(`[Alerts] 🚨 Alerta de ignição gerado (${alertType}) para veículo ${vehicleId}`);
      console.log(`[Notification Push] 📲 Disparando push notification para veículo ${vehicleId} - ${message}`);

      // Dispara push real via FCM
      sendPushNotification(
        vehicleId,
        message,
        `O veículo teve a ignição alterada para ${ignition ? 'LIGADA' : 'DESLIGADA'}.`
      );
    }

    // 2. Atualiza o tracker (status online, última posição conhecida)
    // Usamos 'now' (tempo de recepção no servidor) para last_seen_at e updated_at
    // para evitar falsos offline por divergência de fuso horário no GPS.
    await client.query(
      `UPDATE gt_trackers SET
        status = 'online',
        last_latitude = $1,
        last_longitude = $2,
        last_speed = $3,
        last_ignition = $4,
        last_seen_at = $5,
        battery_level = COALESCE($6, battery_level),
        signal_strength = COALESCE($7, signal_strength),
        updated_at = $8
       WHERE id = $9`,
      [latitude, longitude, speed, ignition, now, batteryLevel, signalStrength, now, trackerId]
    );

    // 3. Insere no histórico com PostGIS (apenas se o tracker tem veículo vinculado e não é ponto de drift parado)
    if (vehicleId) {
      // Filtragem anti-drift: só grava no histórico se a ignição estiver ativa OU se houver velocidade real
      const shouldSaveHistory = ignition === true || speed > 0;
      if (shouldSaveHistory) {
        // Usa a função SQL com o timestamp do ping do GPS
        await client.query(
          `SELECT insert_tracker_position($1, $2, $3, $4, $5, $6, NULL, $7)`,
          [vehicleId, trackerId, latitude, longitude, speed, ignition, pingTime]
        );
      }

      // 4. Lógica de Viagens/Rotas (migrada do Convex)
      await updateTripLogic(client, tracker, vehicleId, trackerId, latitude, longitude, speed, ignition, pingTime);

      await checkSpeedAlert(client, vehicleId, trackerId, speed, latitude, longitude);
      await checkGeofencesPg(client, vehicleId, trackerId, latitude, longitude, speed);
    }

    await client.query('COMMIT');

    if (vehicleId) {
      emitTrackerUpdate(vehicleId, {
        vehicleId,
        trackerId,
        latitude,
        longitude,
        speed,
        ignition,
        batteryLevel,
        signalStrength,
        timestamp: now.getTime(),
      });
    }

    return { success: true, trackerId, vehicleId };

  } catch (err) {
    await client.query('ROLLBACK');
    console.error('[DB] reportPositionPg error:', err.message);
    throw err;
  } finally {
    client.release();
  }
}

/**
 * Marca um tracker como inativo quando perde conexão com o Traccar.
 *
 * Lógica inteligente:
 *   • 'sleeping' → ignição estava desligada (modo sleep/economia normal)
 *   • 'offline'  → ignição estava ligada e sumiu (perda de sinal inesperada)
 *
 * Dessa forma o cliente não confunde "modo descanso" com "problema no rastreador".
 */
export async function setTrackerOfflinePg(imei) {
  try {
    await pool.query(
      `UPDATE gt_trackers SET
        status     = CASE WHEN last_ignition = false THEN 'sleeping'::"TrackerStatus" ELSE 'offline'::"TrackerStatus" END,
        last_speed = 0,
        updated_at = NOW()
       WHERE imei = $1`,
      [imei]
    );
  } catch (err) {
    console.error('[DB] setTrackerOfflinePg error:', err.message);
    throw err;
  }
}

/**
 * Alertas periódicos do watchdog: bateria baixa e sinal perdido prolongado.
 */
export async function runWatchdogAlertsPg() {
  try {
    const lowBatteryRes = await pool.query(
      `SELECT t.id AS tracker_id, t.vehicle_id, t.battery_level,
              t.last_latitude, t.last_longitude, t.last_speed
       FROM gt_trackers t
       WHERE t.vehicle_id IS NOT NULL
         AND t.battery_level IS NOT NULL
         AND t.battery_level < 20
         AND NOT EXISTS (
           SELECT 1 FROM gt_alerts a
           WHERE a.tracker_id = t.id AND a.alert_type = 'low_battery'
             AND a.created_at > NOW() - INTERVAL '1 hour'
         )`
    );
    for (const row of lowBatteryRes.rows) {
      await pool.query(
        `INSERT INTO gt_alerts (id, vehicle_id, tracker_id, alert_type, severity, message, latitude, longitude, speed, acknowledged, created_at)
         VALUES (uuid_generate_v4(), $1, $2, 'low_battery', 'warning', $3, $4, $5, $6, false, NOW())`,
        [
          row.vehicle_id, row.tracker_id,
          `Bateria baixa: ${row.battery_level}%`,
          row.last_latitude, row.last_longitude, row.last_speed || 0,
        ]
      );
      sendPushNotification(row.vehicle_id, 'Bateria baixa', `Bateria do rastreador em ${row.battery_level}%`);
    }

    const signalLostRes = await pool.query(
      `SELECT t.id AS tracker_id, t.vehicle_id, t.last_latitude, t.last_longitude, t.last_speed
       FROM gt_trackers t
       WHERE t.vehicle_id IS NOT NULL
         AND t.status = 'offline'
         AND t.last_ignition = true
         AND t.last_seen_at < NOW() - INTERVAL '30 minutes'
         AND NOT EXISTS (
           SELECT 1 FROM gt_alerts a
           WHERE a.tracker_id = t.id AND a.alert_type = 'signal_lost'
             AND a.created_at > NOW() - INTERVAL '1 hour'
         )`
    );
    for (const row of signalLostRes.rows) {
      await pool.query(
        `INSERT INTO gt_alerts (id, vehicle_id, tracker_id, alert_type, severity, message, latitude, longitude, speed, acknowledged, created_at)
         VALUES (uuid_generate_v4(), $1, $2, 'signal_lost', 'critical', $3, $4, $5, $6, false, NOW())`,
        [
          row.vehicle_id, row.tracker_id,
          'Sinal perdido — veículo com ignição ligada sem comunicação',
          row.last_latitude, row.last_longitude, row.last_speed || 0,
        ]
      );
      sendPushNotification(row.vehicle_id, 'Sinal perdido', 'Rastreador sem comunicação há mais de 30 minutos');
    }
  } catch (err) {
    console.error('[DB] runWatchdogAlertsPg error:', err.message);
  }
}

/**
 * Busca comandos pendentes para um IMEI.
 * Substitui o onUpdate() do Convex — chamado via polling a cada 5s.
 * 
 * @returns {Array<{ id, commandType, payload }>}
 */
export async function getPendingCommandsPg(imei) {
  try {
    const result = await pool.query(
      `SELECT c.id, c.command_type AS "commandType", c.payload
       FROM gt_commands c
       JOIN gt_trackers t ON t.id = c.tracker_id
       WHERE t.imei = $1 AND c.status = 'pending'
       ORDER BY c.created_at ASC`,
      [imei]
    );
    return result.rows;
  } catch (err) {
    console.error('[DB] getPendingCommandsPg error:', err.message);
    return [];
  }
}

/**
 * Marca um comando como confirmado ou falhou.
 */
export async function updateCommandStatusPg(commandId, status) {
  try {
    let queryStr = `UPDATE gt_commands SET status = $1 WHERE id = $2`;
    if (status === 'confirmed') {
      queryStr = `UPDATE gt_commands SET status = $1, confirmed_at = NOW() WHERE id = $2`;
    }
    await pool.query(queryStr, [status, commandId]);
  } catch (err) {
    console.error('[DB] updateCommandStatusPg error:', err.message);
    throw err;
  }
}

// ── Lógica de Viagens (Migrada do Convex gt_trackers:reportPosition) ──────────
async function updateTripLogic(client, tracker, vehicleId, trackerId, latitude, longitude, speed, ignition, now) {
  const STOP_TIMEOUT_MS = 90 * 1000;      // 90 segundos com ignição desligada
  const IDLE_TIMEOUT_MS = 10 * 60 * 1000; // 10 minutos parado com ignição ligada
  const MIN_TRIP_DISTANCE_M = 50;         // 50 metros mínimos
  const MAX_REALISTIC_JUMP_M = 500;       // Salto máximo realista entre pings

  // Busca viagem ativa do veículo
  const tripResult = await client.query(
    `SELECT id, start_time, distance, max_speed, start_latitude, start_longitude
     FROM gt_trips
     WHERE vehicle_id = $1 AND status = 'active'
     LIMIT 1`,
    [vehicleId]
  );

  let activeTrip = tripResult.rows[0] || null;

  if (activeTrip) {
    // Busca o último timestamp no histórico do veículo anterior ao ping atual para detectar gap offline (sleep)
    const lastHistoryRes = await client.query(
      `SELECT timestamp, ST_Y(location) AS latitude, ST_X(location) AS longitude FROM gt_history
       WHERE vehicle_id = $1 AND timestamp < $2
       ORDER BY timestamp DESC LIMIT 1`,
      [vehicleId, now]
    );
    const lastPingTime = lastHistoryRes.rows[0]?.timestamp?.getTime() || null;
    if (lastPingTime) {
      const gapMs = now.getTime() - lastPingTime;
      const GAP_TIMEOUT_MS = 10 * 60 * 1000; // 10 minutos
      if (gapMs > GAP_TIMEOUT_MS) {
        // Encerra a viagem ativa anterior usando o último ping do histórico como end_time!
        const lastLat = lastHistoryRes.rows[0]?.latitude ?? activeTrip.start_latitude;
        const lastLng = lastHistoryRes.rows[0]?.longitude ?? activeTrip.start_longitude;
        const lastPingDate = new Date(lastPingTime);

        if (parseFloat(activeTrip.distance) >= MIN_TRIP_DISTANCE_M) {
          await client.query(
            `UPDATE gt_trips SET
              status = 'completed', end_time = $1,
              end_latitude = $2, end_longitude = $3
             WHERE id = $4`,
            [lastPingDate, lastLat, lastLng, activeTrip.id]
          );
          console.log(`[Trips] 🚗 Viagem ativa anterior ${activeTrip.id} fechada retroativamente em ${lastPingDate.toISOString()} devido a gap offline de ${(gapMs / 60000).toFixed(1)} min.`);
        } else {
          await client.query(`DELETE FROM gt_trips WHERE id = $1`, [activeTrip.id]);
          console.log(`[Trips] 🚗 Viagem ativa fantasma anterior ${activeTrip.id} deletada devido a gap offline.`);
        }
        activeTrip = null;
      }
    }
  }

  if (activeTrip) {
    let shouldCloseTrip = false;

    if (ignition === false) {
      // Caso ignição desligada: verifica há quanto tempo ela foi desligada no histórico
      const lastIgnitionResult = await client.query(
        `SELECT timestamp FROM gt_history
         WHERE vehicle_id = $1 AND ignition = true
         ORDER BY timestamp DESC LIMIT 1`,
        [vehicleId]
      );
      const lastIgnitionTime = lastIgnitionResult.rows[0]?.timestamp?.getTime() || activeTrip.start_time.getTime();
      const stoppedMs = now.getTime() - lastIgnitionTime;

      if (stoppedMs > STOP_TIMEOUT_MS) {
        shouldCloseTrip = true;
      }
    } else {
      // Caso ignição ligada ou null (fallback): verifica há quanto tempo está sem movimento real (> 5 km/h)
      const lastMvResult = await client.query(
        `SELECT timestamp FROM gt_history
         WHERE vehicle_id = $1 AND speed > 5
         ORDER BY timestamp DESC LIMIT 1`,
        [vehicleId]
      );
      const lastMvTime = lastMvResult.rows[0]?.timestamp?.getTime() || activeTrip.start_time.getTime();
      const idleMs = now.getTime() - lastMvTime;

      if (idleMs > IDLE_TIMEOUT_MS) {
        shouldCloseTrip = true;
      }
    }

    if (shouldCloseTrip) {
      // Encerra a viagem
      if (parseFloat(activeTrip.distance) >= MIN_TRIP_DISTANCE_M) {
        await client.query(
          `UPDATE gt_trips SET
            status = 'completed', end_time = $1,
            end_latitude = $2, end_longitude = $3
           WHERE id = $4`,
          [now, latitude, longitude, activeTrip.id]
        );
      } else {
        // Viagem fantasma — deleta
        await client.query(`DELETE FROM gt_trips WHERE id = $1`, [activeTrip.id]);
      }
    } else if (speed > 2) {
      // Em movimento: acumula distância
      const lastLat = tracker.last_latitude ?? latitude;
      const lastLng = tracker.last_longitude ?? longitude;
      const dist = haversineMeters(lastLat, lastLng, latitude, longitude);
      const isRealistic = dist < MAX_REALISTIC_JUMP_M;

      await client.query(
        `UPDATE gt_trips SET
          distance = distance + $1,
          max_speed = GREATEST(max_speed, $2),
          end_latitude = $3, end_longitude = $4
         WHERE id = $5`,
        [
          isRealistic && dist > 5 ? dist : 0,
          speed,
          latitude, longitude,
          activeTrip.id
        ]
      );
    }
  } else {
    // Inicia nova viagem se a ignição estiver ativa e velocidade > 3,
    // ou se ignição for nula/indefinida (fallback) e velocidade > 5
    const hasIgnitionSupport = ignition !== null && ignition !== undefined;
    const shouldStart = (hasIgnitionSupport && ignition === true && speed > 3) || 
                        (!hasIgnitionSupport && speed > 5);

    if (shouldStart) {
      await client.query(
        `INSERT INTO gt_trips (
          id, vehicle_id, tracker_id, start_time,
          start_latitude, start_longitude,
          end_latitude, end_longitude,
          distance, max_speed, status
         ) VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $4, $5, 0, $6, 'active')`,
        [vehicleId, trackerId, now, latitude, longitude, speed]
      );
    }
  }
}

/**
 * Atualiza bateria, sinal e status online do tracker durante o heartbeat.
 */
export async function updateTrackerHeartbeatPg(imei, batteryLevel, signalStrength, ignition) {
  try {
    await pool.query(
      `UPDATE gt_trackers SET 
        status = 'online',
        battery_level = COALESCE($1, battery_level),
        signal_strength = COALESCE($2, signal_strength),
        last_ignition = COALESCE($3, last_ignition),
        last_seen_at = NOW(),
        updated_at = NOW()
       WHERE imei = $4`,
      [batteryLevel, signalStrength, ignition, imei]
    );
  } catch (err) {
    console.error('[DB] updateTrackerHeartbeatPg error:', err.message);
  }
}

/**
 * Atualiza o status de bloqueio do motor no tracker.
 * Chamado quando o rastreador confirma o comando RELAY via reply TCP.
 *
 * @param {string} imei - IMEI do rastreador
 * @param {boolean} isBlocked - true = motor bloqueado, false = motor desbloqueado
 */
export async function updateTrackerBlockStatusPg(imei, isBlocked) {
  try {
    await pool.query(
      `UPDATE gt_trackers SET
        is_blocked = $1,
        updated_at = NOW()
       WHERE imei = $2`,
      [isBlocked, imei]
    );
  } catch (err) {
    console.error('[DB] updateTrackerBlockStatusPg error:', err.message);
  }
}

// ── Haversine em metros ────────────────────────────────────────────────────────
function haversineMeters(lat1, lng1, lat2, lng2) {
  const R = 6371000;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLng = ((lng2 - lng1) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((lat1 * Math.PI) / 180) * Math.cos((lat2 * Math.PI) / 180) * Math.sin(dLng / 2) ** 2;
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

export { pool };
