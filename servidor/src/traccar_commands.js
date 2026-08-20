// ============================================================
// traccar_commands.js — Envio de Comandos via API do Traccar
// FlowOS / SentinelaGPS
// ============================================================
//
// Substitui a função sendCommandToTracker() do server.js.
// Em vez de escrever bytes raw no socket TCP (o que o server.js fazia),
// agora enviamos o comando via API REST do Traccar, que por sua vez
// entrega ao rastreador via a conexão TCP que ele gerencia.
//
// Autenticação Traccar v6:
//   Usa sessão por cookie (POST /api/session com form data).
//   O cookie JSESSIONID é reutilizado enquanto válido.
//
// Mapeamento de commandType (nosso) → type (Traccar):
//   block_engine       → engineStop
//   unblock_engine     → engineResume
//   request_location   → positionSingle
//   reset_device       → rebootDevice
//   set_interval       → custom (com payload)
//   custom             → custom (com payload)
// ============================================================

import { imeiToTraccarId } from './traccar_webhook.js';
import { pool } from './db.js';

// ── Configurações da API do Traccar ──────────────────────────────────────────
function getTraccarConfig() {
  return {
    apiUrl: process.env.TRACCAR_API_URL || 'http://localhost:8082',
    email:  process.env.TRACCAR_ADMIN_USER || 'admin@flowos.com',
    pass:   process.env.TRACCAR_ADMIN_PASS || 'FlowOS2024!',
  };
}

// ── Gerenciamento de Sessão (cookie JSESSIONID) ───────────────────────────────
let sessionCookie = null;
let sessionExpiresAt = 0;
const SESSION_TTL_MS = 20 * 60 * 1000; // 20 minutos

async function getSessionCookie() {
  const now = Date.now();
  if (sessionCookie && now < sessionExpiresAt) {
    return sessionCookie;
  }

  const { apiUrl, email, pass } = getTraccarConfig();
  const body = new URLSearchParams({ email, password: pass });

  try {
    const res = await fetch(`${apiUrl}/api/session`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: body.toString(),
    });

    if (!res.ok) {
      throw new Error(`HTTP ${res.status} ao fazer login no Traccar`);
    }

    // Extrai cookie JSESSIONID do header Set-Cookie
    const setCookie = res.headers.get('set-cookie') || '';
    const match = setCookie.match(/JSESSIONID=([^;]+)/);
    if (!match) {
      throw new Error('Cookie JSESSIONID não encontrado na resposta do Traccar');
    }

    sessionCookie = `JSESSIONID=${match[1]}`;
    sessionExpiresAt = now + SESSION_TTL_MS;
    console.log('[Commands] ✅ Sessão Traccar renovada com sucesso');
    return sessionCookie;

  } catch (err) {
    sessionCookie = null;
    sessionExpiresAt = 0;
    console.error('[Commands] ❌ Falha ao autenticar no Traccar:', err.message);
    throw err;
  }
}

// Helper para fazer fetch autenticado com retry em caso de sessão expirada
async function traccarFetch(path, options = {}) {
  const { apiUrl } = getTraccarConfig();
  const cookie = await getSessionCookie();

  const res = await fetch(`${apiUrl}${path}`, {
    ...options,
    headers: {
      ...options.headers,
      Cookie: cookie,
    },
  });

  // Se 401/403, tenta renovar a sessão e retry
  if (res.status === 401 || res.status === 403) {
    sessionCookie = null;
    sessionExpiresAt = 0;
    const newCookie = await getSessionCookie();
    return fetch(`${apiUrl}${path}`, {
      ...options,
      headers: {
        ...options.headers,
        Cookie: newCookie,
      },
    });
  }

  return res;
}

// ── Mapeamento de tipos de comando ────────────────────────────────────────────
function mapCommandType(commandType, payload) {
  switch (commandType) {
    case 'block_engine':
    case 'block_engine_force':
      return { type: 'custom', attributes: { data: 'RELAY,1#' } };
    case 'unblock_engine':
      return { type: 'custom', attributes: { data: 'RELAY,0#' } };
    case 'request_location':
      return { type: 'positionSingle', attributes: {} };
    case 'reset_device':
      return { type: 'rebootDevice', attributes: {} };
    case 'set_interval':
    case 'custom':
    case 'sleep_on':
    case 'sleep_off':
    case 'static_interval':
    case 'interval_normal':
    case 'interval_eco':
    case 'interval_fast':
      return { type: 'custom', attributes: { data: payload || '' } };
    case 'get_info':
      return { type: 'positionPeriodic', attributes: { frequency: 30 } };
    default:
      console.warn(`[Commands] Tipo de comando desconhecido: ${commandType}`);
      return null;
  }
}

// ── Busca o deviceId do Traccar pelo IMEI ─────────────────────────────────────
async function getTraccarDeviceId(imei) {
  if (imeiToTraccarId.has(imei)) {
    return imeiToTraccarId.get(imei);
  }

  try {
    const res = await traccarFetch(`/api/devices?uniqueId=${imei}`);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const devices = await res.json();
    if (devices && devices.length > 0) {
      imeiToTraccarId.set(imei, devices[0].id);
      return devices[0].id;
    }
    console.warn(`[Commands] Device IMEI ${imei} não encontrado no Traccar`);
    return null;
  } catch (err) {
    console.error(`[Commands] Erro ao buscar device ${imei}:`, err.message);
    return null;
  }
}

// ── Envio de Comando via API do Traccar ───────────────────────────────────────
export async function sendCommandViaTraccar(imei, commandType, payload) {
  const mapped = mapCommandType(commandType, payload);
  if (!mapped) return { success: false, reason: 'Tipo de comando inválido' };

  const deviceId = await getTraccarDeviceId(imei);
  if (!deviceId) {
    return { success: false, reason: `Device IMEI ${imei} não registrado no Traccar` };
  }

  const body = JSON.stringify({ deviceId, type: mapped.type, attributes: mapped.attributes });

  console.log(`[Commands] Enviando "${commandType}" (${mapped.type}) ao IMEI ${imei} via Traccar...`);

  try {
    const res = await traccarFetch('/api/commands/send', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body,
    });

    if (res.ok) {
      console.log(`[Commands] ✅ Comando "${commandType}" entregue ao Traccar para IMEI ${imei}`);
      return { success: true };
    } else {
      const text = await res.text();
      console.error(`[Commands] ❌ Traccar rejeitou: HTTP ${res.status} — ${text}`);
      return { success: false, reason: `Traccar HTTP ${res.status}: ${text}` };
    }
  } catch (err) {
    console.error(`[Commands] ❌ Erro de rede para ${imei}:`, err.message);
    return { success: false, reason: err.message };
  }
}

// ── Envio de Todos os Comandos Pendentes de um IMEI ───────────────────────────
export async function sendPendingCommandsViaTraccar(imei) {
  try {
    const result = await pool.query(
      `SELECT c.id, c.command_type AS "commandType", c.payload
       FROM gt_commands c
       JOIN gt_trackers t ON t.id = c.tracker_id
       WHERE t.imei = $1 AND c.status = 'pending'
       ORDER BY c.created_at ASC`,
      [imei]
    );

    const commands = result.rows;
    if (!commands || commands.length === 0) {
      return { sent: 0, total: 0 };
    }

    let sent = 0;
    for (const cmd of commands) {
      const res = await sendCommandViaTraccar(imei, cmd.commandType, cmd.payload);
      if (res.success) {
        await pool.query(
          `UPDATE gt_commands SET status = 'confirmed', confirmed_at = NOW() WHERE id = $1`,
          [cmd.id]
        );
        
        // Atualiza o estado is_blocked do tracker localmente no banco
        if (cmd.commandType === 'block_engine' || cmd.commandType === 'block_engine_force') {
          await pool.query(
            `UPDATE gt_trackers SET is_blocked = true, updated_at = NOW() WHERE imei = $1`,
            [imei]
          );
        } else if (cmd.commandType === 'unblock_engine') {
          await pool.query(
            `UPDATE gt_trackers SET is_blocked = false, updated_at = NOW() WHERE imei = $1`,
            [imei]
          );
        }
        
        sent++;
      } else {
        await pool.query(
          `UPDATE gt_commands SET status = 'failed', error_message = $1 WHERE id = $2`,
          [res.reason, cmd.id]
        );
      }
    }

    return { sent, total: commands.length };
  } catch (err) {
    console.error(`[Commands] Erro ao processar comandos pendentes para ${imei}:`, err.message);
    throw err;
  }
}

// ── Bloqueio Forçado (Teste) ──────────────────────────────────────────────────
export async function forceBlockEngine(imei) {
  return sendCommandViaTraccar(imei, 'block_engine_force', null);
}

// ── Registro de IMEI no Traccar ───────────────────────────────────────────────
export async function registerImeiInTraccar(imei, name) {
  try {
    const existing = await traccarFetch(`/api/devices?uniqueId=${imei}`);
    const existingDevices = await existing.json();
    if (existingDevices && existingDevices.length > 0) {
      console.log(`[Commands] IMEI ${imei} já registrado (ID: ${existingDevices[0].id})`);
      imeiToTraccarId.set(imei, existingDevices[0].id);
      return existingDevices[0];
    }

    const res = await traccarFetch('/api/devices', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name: name || `Rastreador ${imei}`, uniqueId: imei }),
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${await res.text()}`);
    const created = await res.json();
    imeiToTraccarId.set(imei, created.id);
    console.log(`[Commands] ✅ IMEI ${imei} registrado no Traccar (ID: ${created.id})`);
    return created;
  } catch (err) {
    console.error(`[Commands] Erro ao registrar IMEI ${imei}:`, err.message);
    return null;
  }
}

// ── Lista Devices no Traccar ──────────────────────────────────────────────────
export async function listTraccarDevices() {
  try {
    const res = await traccarFetch('/api/devices?all=true');
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return await res.json();
  } catch (err) {
    console.error('[Commands] Erro ao listar devices:', err.message);
    return [];
  }
}
