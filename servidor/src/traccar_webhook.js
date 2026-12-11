// ============================================================
// traccar_webhook.js — Receptor de Posições do Traccar
// FlowOS / SentinelaGPS
// ============================================================
//
// Este módulo substitui a lógica de recepção TCP do server.js.
// O Traccar decodifica os bytes do rastreador e envia um JSON
// limpo para POST /internal/traccar-webhook.
//
// Responsabilidades:
//   - Receber posições do Traccar via webhook HTTP
//   - Mapear deviceId (Traccar) → IMEI → trackerId (nosso banco)
//   - Chamar reportPositionPg() do db.js (lógica preservada intacta)
//   - Registrar devices novos automaticamente no Traccar
//   - Marcar tracker online/offline via eventos de conexão
//
// Formato do payload enviado pelo Traccar:
// {
//   "event": { "id": ..., "type": "deviceOnline"|"positionChanged"|... },
//   "device": { "id": ..., "uniqueId": "IMEI", "status": "online"|"offline" },
//   "position": {
//     "latitude": -23.5505,
//     "longitude": -46.6333,
//     "speed": 0.0,          // nós marítimos (Traccar padrão)
//     "course": 0.0,
//     "attributes": {
//       "ignition": true|false,
//       "batteryLevel": 80,
//       "rssi": 20
//     }
//   }
// }
// ============================================================

import express from 'express';
import {
  reportPositionPg,
  setTrackerOfflinePg,
  updateTrackerHeartbeatPg,
  updateTrackerBlockStatusPg,
  pool,
} from './db.js';

const router = express.Router();

function inferBlockStateFromResult(resultText) {
  const t = (resultText || '').toLowerCase();
  if (t.includes('cut off') || (t.includes('fuel supply') && t.includes('cut off'))) return true;
  if (t.includes('restore fuel') || (t.includes('fuel supply') && t.includes('resume'))) return false;
  return null;
}

function isSuccessfulCommandResult(resultText) {
  const t = (resultText || '').toLowerCase();
  if (!t) return false;
  if (t.includes('success')) return true;
  if (t.includes('already in the state')) return true;
  return inferBlockStateFromResult(resultText) !== null;
}

// ── Cache IMEI → traccarDeviceId (evita consultas repetidas ao Traccar) ───────
const imeiToTraccarId = new Map();

// ── Constantes ────────────────────────────────────────────────────────────────
// Velocidade mínima para considerar movimento real (filtro de drift GPS)
const GPS_DRIFT_SPEED_THRESHOLD = parseFloat(process.env.GPS_DRIFT_SPEED_THRESHOLD || '22');

// Converte velocidade de nós (Traccar default) para km/h
function knotsToKmh(knots) {
  return knots * 1.852;
}

// ── Mapeamento de sinal GSM (RSSI → 0-5 bars) ────────────────────────────────
function rssiToBars(rssi) {
  if (rssi === undefined || rssi === null) return null;

  // 1. Se for sinal em dBm (valores negativos, ex: -85 dBm)
  if (rssi < 0) {
    if (rssi >= -70)  return 5;
    if (rssi >= -85)  return 4;
    if (rssi >= -95)  return 3;
    if (rssi >= -105) return 2;
    if (rssi >= -113) return 1;
    return 0;
  }

  // 2. Se for escala de barras do GT06/J16 (valores de 0 a 4) enviado pelo Traccar
  // Mapeamos proporcionalmente de 0-4 para a escala de 0-5
  if (rssi <= 4) {
    if (rssi === 4) return 5; // Excelente
    if (rssi === 3) return 4; // Bom
    if (rssi === 2) return 3; // Regular
    if (rssi === 1) return 2; // Fraco
    return 0;                 // Sem sinal
  }

  // 3. Se for escala CSQ padrão (0 a 31)
  if (rssi >= 25) return 5;
  if (rssi >= 20) return 4;
  if (rssi >= 15) return 3;
  if (rssi >= 10) return 2;
  if (rssi >= 5)  return 1;
  return 0;
}

// ── Registro automático de device no Traccar ──────────────────────────────────
// Quando um IMEI novo se conecta, o Traccar notifica via webhook.
// Se o device ainda não existe no Traccar, precisamos criá-lo.
// Mas geralmente o Traccar auto-registra ao receber a conexão TCP do J16.
// Esta função é apenas um fallback de segurança.
async function ensureDeviceRegistered(imei) {
  if (imeiToTraccarId.has(imei)) return imeiToTraccarId.get(imei);

  const TRACCAR_API = process.env.TRACCAR_API_URL || 'http://localhost:8082';
  const user = process.env.TRACCAR_ADMIN_USER || 'admin';
  const pass = process.env.TRACCAR_ADMIN_PASS || 'admin';
  const authHeader = 'Basic ' + Buffer.from(`${user}:${pass}`).toString('base64');

  try {
    // Busca se já existe no Traccar
    const searchRes = await fetch(`${TRACCAR_API}/api/devices?uniqueId=${imei}`, {
      headers: { Authorization: authHeader },
    });
    const devices = await searchRes.json();

    if (devices && devices.length > 0) {
      imeiToTraccarId.set(imei, devices[0].id);
      return devices[0].id;
    }

    // Não existe — cria automaticamente
    const createRes = await fetch(`${TRACCAR_API}/api/devices`, {
      method: 'POST',
      headers: { Authorization: authHeader, 'Content-Type': 'application/json' },
      body: JSON.stringify({ name: `Rastreador ${imei}`, uniqueId: imei }),
    });
    const created = await createRes.json();
    imeiToTraccarId.set(imei, created.id);
    console.log(`[Webhook] ✅ Device auto-registrado no Traccar: IMEI ${imei} → ID ${created.id}`);
    return created.id;

  } catch (err) {
    console.error(`[Webhook] Erro ao registrar device ${imei} no Traccar:`, err.message);
    return null;
  }
}

// ── Handler Principal: POST /internal/traccar-webhook ─────────────────────────
router.post('/', async (req, res) => {
  // Responde imediatamente ao Traccar (não pode bloquear)
  res.status(200).json({ ok: true });

  const { event, device, position } = req.body;

  if (!device || !device.uniqueId) {
    console.warn('[Webhook] Payload sem device.uniqueId — ignorado');
    return;
  }

  const imei = device.uniqueId;
  const eventType = event?.type || 'unknown';

  console.log(`[Webhook] Evento: ${eventType} | IMEI: ${imei}`);

  // Cache do deviceId do Traccar
  if (device.id) {
    imeiToTraccarId.set(imei, device.id);
  } else {
    await ensureDeviceRegistered(imei);
  }

  // ── Evento de Resultado de Comando (commandResult) ─────────────────────────
  if (eventType === 'commandResult') {
    try {
      const resultText = event?.attributes?.result || '';
      console.log(`[Webhook] 📥 Command Result para IMEI ${imei}: "${resultText}"`);
      
      // 1. Busca o tracker no banco
      const trackerRes = await pool.query('SELECT id FROM gt_trackers WHERE imei = $1', [imei]);
      if (trackerRes.rows.length > 0) {
        const trackerId = trackerRes.rows[0].id;
        
        // 2. Busca comando recente (pending ou failed por timeout/SMS antes da confirmação)
        if (!isSuccessfulCommandResult(resultText)) {
          console.log(`[Webhook] Resultado ignorado (não indica sucesso): "${resultText}"`);
          return;
        }

        const cmdRes = await pool.query(
          `SELECT id, command_type FROM gt_commands
           WHERE tracker_id = $1
             AND command_type::text IN ('block_engine', 'unblock_engine')
             AND (
               status = 'pending'
               OR (
                 status = 'failed'
                 AND created_at > NOW() - INTERVAL '5 minutes'
                 AND (
                   error_message LIKE '%Timeout de GPRS%'
                   OR error_message LIKE '%Falha no SMS fallback%'
                 )
               )
             )
           ORDER BY created_at DESC
           LIMIT 1`,
          [trackerId]
        );

        const blockState = inferBlockStateFromResult(resultText);

        if (cmdRes.rows.length > 0) {
          const cmd = cmdRes.rows[0];
          console.log(`[Webhook] Encontrado comando correspondente: ID ${cmd.id}, Tipo ${cmd.command_type}`);

          await pool.query(
            `UPDATE gt_commands
             SET status = 'confirmed', confirmed_at = NOW(), error_message = $1
             WHERE id = $2`,
            [`Confirmado via Webhook: ${resultText}`, cmd.id]
          );

          if (cmd.command_type === 'block_engine') {
            await updateTrackerBlockStatusPg(imei, true);
            console.log(`[Webhook] Estado de bloqueio do motor atualizado para BLOQUEADO (true) para IMEI ${imei}`);
          } else if (cmd.command_type === 'unblock_engine') {
            await updateTrackerBlockStatusPg(imei, false);
            console.log(`[Webhook] Estado de bloqueio do motor atualizado para DESBLOQUEADO (false) para IMEI ${imei}`);
          }
        } else if (blockState !== null) {
          await updateTrackerBlockStatusPg(imei, blockState);
          console.log(`[Webhook] Estado de bloqueio inferido (${blockState}) para IMEI ${imei} a partir do resultText`);
        } else {
          console.log(`[Webhook] Nenhum comando recente encontrado para o tracker ${trackerId}`);
        }
      }
    } catch (err) {
      console.error(`[Webhook] Erro ao processar commandResult para IMEI ${imei}:`, err.message);
    }
    return;
  }

  // ── Eventos de Conexão/Desconexão ─────────────────────────────────────────
  if (eventType === 'deviceOffline' || device.status === 'offline') {
    try {
      await setTrackerOfflinePg(imei);
      console.log(`[Webhook] 💤 IMEI ${imei} inativo (sleeping ou offline dependendo da ignição)`);
    } catch (err) {
      console.error(`[Webhook] Erro ao marcar inativo IMEI ${imei}:`, err.message);
    }
    return;
  }

  // ── Evento de Heartbeat (sem posição) ─────────────────────────────────────
  if (eventType === 'deviceOnline' && !position) {
    try {
      const deviceAttrs = device?.attributes || {};
      const batteryLevel = deviceAttrs.batteryLevel ?? null;
      const signalStrength = rssiToBars(deviceAttrs.rssi);
      const ignition = deviceAttrs.ignition !== undefined ? (deviceAttrs.ignition === true || deviceAttrs.ignition === 1) : null;
      await updateTrackerHeartbeatPg(imei, batteryLevel, signalStrength, ignition);
      console.log(`[Webhook] 💓 Heartbeat IMEI ${imei}`);
    } catch (err) {
      console.error(`[Webhook] Erro no heartbeat IMEI ${imei}:`, err.message);
    }
    return;
  }

  // Se for um webhook de evento (objeto event presente) e chegou até aqui, significa que é um
  // evento que não requer processamento de posição (como deviceIgnitionOn/Off, etc.).
  // Retornamos para evitar processar a posição em duplicidade (pois o webhook de posições já trata).
  if (event) {
    console.log(`[Webhook] Evento "${eventType}" com posição recebida — ignorado para evitar duplicidade`);
    return;
  }

  // ── Evento de Posição ─────────────────────────────────────────────────────
  if (!position) {
    console.log(`[Webhook] Evento ${eventType} sem posição — ignorado`);
    return;
  }

  const attrs = position.attributes || {};

  // Extrai dados do payload do Traccar
  const latitude  = position.latitude;
  const longitude = position.longitude;
  const ignition  = attrs.ignition === true || attrs.ignition === 1;
  const batteryLevel    = attrs.batteryLevel ?? null;
  const signalStrength  = rssiToBars(attrs.rssi);
  const gpsTime         = position.fixTime || position.deviceTime || null;

  // Converte velocidade (nós → km/h) e aplica filtro anti-drift
  let speedKmh = knotsToKmh(position.speed || 0);
  if (!ignition) {
    speedKmh = 0; // Ignição desligada → velocidade zero (anti-drift)
  } else if (speedKmh < GPS_DRIFT_SPEED_THRESHOLD) {
    speedKmh = 0; // Abaixo do limiar → drift GPS, considera parado
  }

  console.log(
    `[Webhook] 📍 Posição IMEI ${imei}: ` +
    `Lat ${latitude?.toFixed(6)}, Lng ${longitude?.toFixed(6)}, ` +
    `Speed ${speedKmh.toFixed(1)} km/h, Ignition: ${ignition ? 'ON' : 'OFF'}, GPSTime: ${gpsTime}`
  );

  try {
    const result = await reportPositionPg(
      imei,
      latitude,
      longitude,
      speedKmh,
      ignition,
      batteryLevel,
      signalStrength,
      gpsTime
    );

    if (result.success) {
      console.log(
        `[Webhook] ✅ PostgreSQL OK — IMEI ${imei} | ` +
        `TrackerID: ${result.trackerId} | VehicleID: ${result.vehicleId || 'sem vínculo'}`
      );
    } else {
      console.warn(`[Webhook] ⚠️  PostgreSQL falhou para IMEI ${imei}: ${result.reason}`);
    }
  } catch (err) {
    console.error(`[Webhook] ❌ Erro ao salvar posição IMEI ${imei}:`, err.message);
  }
});

// ── Handler: POST /internal/traccar-heartbeat ─────────────────────────────────
// Rota alternativa para heartbeats explícitos enviados pelo Traccar
router.post('/heartbeat', async (req, res) => {
  res.status(200).json({ ok: true });

  const { device, position } = req.body;
  if (!device?.uniqueId) return;

  const imei = device.uniqueId;
  const attrs = position?.attributes || {};

  try {
    await updateTrackerHeartbeatPg(
      imei,
      attrs.batteryLevel ?? null,
      rssiToBars(attrs.rssi),
      attrs.ignition ?? false
    );
    console.log(`[Webhook] 💓 Heartbeat processado para IMEI ${imei}`);
  } catch (err) {
    console.error(`[Webhook] Erro heartbeat IMEI ${imei}:`, err.message);
  }
});

export { router as traccarWebhookRouter, imeiToTraccarId };
