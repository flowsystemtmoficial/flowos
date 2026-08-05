// ============================================================
// server.js — Servidor TCP GuardianTracker360 (J16 Protocol)
// FlowOS — REFATORADO: Convex → PostgreSQL
// ============================================================
//
// Mudanças arquiteturais:
//   - ConvexClient substituído por pool PostgreSQL local (db.js)
//   - reportPosition → reportPositionPg()
//   - setOffline → setTrackerOfflinePg()
//   - onUpdate commands → polling HTTP interno a cada 5s
//   - URLs Convex hardcoded REMOVIDAS
//   - Configuração via .env (TCP_PORT, HTTP_PORT, GUARDIAN_DATABASE_URL)

import net from "net";
import express from 'express';
import cors from 'cors';
import proxy from 'express-http-proxy';
import dotenv from 'dotenv';
import {
  reportPositionPg,
  setTrackerOfflinePg,
  getPendingCommandsPg,
  updateCommandStatusPg,
  updateTrackerHeartbeatPg
} from './db.js';
import convexEmu from './convex_emu.js';
import authRouter from './auth.js';

// ── Carrega variáveis de ambiente ─────────────────────────────────────────────
dotenv.config();

console.log('[Server] 🚀 FlowOS TCP Server iniciando...');
console.log(`[Server] 🗄️  Banco: ${process.env.GUARDIAN_DATABASE_URL?.replace(/:([^@]+)@/, ':***@') || 'NÃO CONFIGURADO!'}`);

const activeSockets = new Set();
const PORT = parseInt(process.env.TCP_PORT || '5000');
const HTTP_PORT = parseInt(process.env.HTTP_PORT || '4000');

// ── Intervalo de polling de comandos pendentes (substitui Convex WebSocket) ───
const COMMAND_POLL_INTERVAL_MS = 5000; // 5 segundos

// ── CRC Calculation (protocolo GT06/J16) ──────────────────────────────────────
function calculateCRC(buffer) {
  let crc = 0xFFFF;
  for (let i = 0; i < buffer.length; i++) {
    crc ^= buffer[i];
    for (let j = 0; j < 8; j++) {
      if (crc & 1) {
        crc = (crc >>> 1) ^ 0x8408;
      } else {
        crc = (crc >>> 1);
      }
    }
  }
  return ~crc & 0xFFFF;
}

// ── Polling de Comandos Pendentes ─────────────────────────────────────────────
// Substitui o convexClient.onUpdate("gt_commands:getPendingByImei")
// Executa a cada 5s para cada socket ativo que tenha IMEI registrado
async function pollPendingCommands(socket) {
  if (!socket.imei || socket.destroyed) return;

  try {
    const commands = await getPendingCommandsPg(socket.imei);
    if (commands && commands.length > 0) {
      for (const cmd of commands) {
        await sendCommandToTracker(socket, cmd);
      }
    }
  } catch (err) {
    console.error(`[Server] Erro no polling de comandos para ${socket.imei}:`, err.message);
  }
}

function startCommandPolling(socket) {
  // Cancela polling anterior se existir
  if (socket.commandPollInterval) {
    clearInterval(socket.commandPollInterval);
  }
  socket.commandPollInterval = setInterval(
    () => pollPendingCommands(socket),
    COMMAND_POLL_INTERVAL_MS
  );
  console.log(`[Server] Polling de comandos iniciado para IMEI: ${socket.imei} (a cada ${COMMAND_POLL_INTERVAL_MS / 1000}s)`);
}

function stopCommandPolling(socket) {
  if (socket.commandPollInterval) {
    clearInterval(socket.commandPollInterval);
    socket.commandPollInterval = null;
  }
}

// ── TCP Server ────────────────────────────────────────────────────────────────
const server = net.createServer((socket) => {
  console.log(`[Server] New tracker connected from ${socket.remoteAddress}:${socket.remotePort}`);
  activeSockets.add(socket);

  // Estado do socket
  socket.imei = null;
  socket.ignition = false;
  socket.lastSeen = Date.now();
  socket.batteryLevel = undefined;
  socket.signalStrength = undefined;
  socket.commandPollInterval = null;

  let buffer = Buffer.alloc(0);

  socket.on("data", async (chunk) => {
    buffer = Buffer.concat([buffer, chunk]);

    while (buffer.length >= 5) {
      let startIdx = -1;
      for (let i = 0; i < buffer.length - 1; i++) {
        if (buffer[i] === 0x78 && buffer[i + 1] === 0x78) {
          startIdx = i;
          break;
        }
      }

      if (startIdx === -1) {
        buffer = buffer.slice(buffer.length - 1);
        break;
      }

      if (startIdx > 0) buffer = buffer.slice(startIdx);
      if (buffer.length < 5) break;

      const lengthValue = buffer[2];
      const packetLength = lengthValue + 5;

      if (buffer.length < packetLength) break;

      const packet = buffer.slice(0, packetLength);
      buffer = buffer.slice(packetLength);

      try {
        await parsePacket(packet, socket);
      } catch (err) {
        console.error(`[Server] Error parsing packet from ${socket.remoteAddress}:${socket.remotePort}:`, err);
      }
    }
  });

  socket.on("close", async () => {
    console.log(`[Server] Tracker disconnected: ${socket.imei || "unknown"} (${socket.remoteAddress}:${socket.remotePort})`);
    activeSockets.delete(socket);
    stopCommandPolling(socket);

    if (socket.imei) {
      try {
        await setTrackerOfflinePg(socket.imei);
        console.log(`[Server] ✅ Marked tracker IMEI ${socket.imei} as offline in PostgreSQL`);
      } catch (err) {
        console.error(`[Server] Error marking tracker as offline:`, err.message);
      }
    }
  });

  socket.on("error", (err) => {
    console.error(`[Server] Socket error from ${socket.imei || "unknown"} (${socket.remoteAddress}:${socket.remotePort}):`, err.message);
  });
});

// ── Packet Parser ─────────────────────────────────────────────────────────────
async function parsePacket(buf, socket) {
  if (buf[buf.length - 2] !== 0x0D || buf[buf.length - 1] !== 0x0A) {
    console.log(`[Server] Invalid packet stop bits: ${buf.toString("hex")}`);
    return;
  }

  const protocol = buf[3];
  const serialNumber = buf.readUInt16BE(buf.length - 6);
  const receivedCrc = buf.readUInt16BE(buf.length - 4);

  const crcData = buf.slice(2, buf.length - 4);
  const calculatedCrc = calculateCRC(crcData);

  if (calculatedCrc !== receivedCrc) {
    console.log(`[Server] CRC Mismatch (Ignored). Expected: ${calculatedCrc.toString(16)}, Received: ${receivedCrc.toString(16)}`);
  }

  switch (protocol) {
    case 0x01: handleLogin(buf, socket, serialNumber); break;
    case 0x13: handleHeartbeat(buf, socket, serialNumber); break;
    case 0x12:
    case 0x22: await handleLocation(buf, socket, serialNumber); break;
    case 0x18: handleLbs(buf, socket, serialNumber); break;
    case 0x15: handleCommandReply(buf, socket, serialNumber); break;
    default:
      console.log(`[Server] Received unhandled protocol packet 0x${protocol.toString(16).toUpperCase()} from ${socket.imei || "unknown"}`);
  }
}

// ── Command Reply ─────────────────────────────────────────────────────────────
async function handleCommandReply(buf, socket, serialNumber) {
  const infoData = buf.slice(4, buf.length - 6);
  let replyText = "";
  for (let i = 0; i < infoData.length; i++) {
    const charCode = infoData[i];
    if (charCode >= 32 && charCode <= 126) replyText += String.fromCharCode(charCode);
  }
  console.log(`[Server] Command reply from IMEI ${socket.imei || "unknown"}: ${replyText.trim()}`);

  if (socket.imei) {
    // Tenta fazer o parsing de coordenadas se a mensagem contiver Lat/Lon de última posição
    const match = replyText.match(/Lat:\s*([NS])\s*([0-9.]+)\s*,\s*Lon:\s*([EW])\s*([0-9.]+)/i);
    if (match) {
      const latDir = match[1].toUpperCase();
      let latVal = parseFloat(match[2]);
      if (latDir === 'S') latVal = -latVal;

      const lngDir = match[3].toUpperCase();
      let lngVal = parseFloat(match[4]);
      if (lngDir === 'W') lngVal = -lngVal;

      console.log(`[Server] Parsed coordinates from command reply for IMEI ${socket.imei}: Lat ${latVal.toFixed(6)}, Lng ${lngVal.toFixed(6)}`);
      try {
        await reportPositionPg(socket.imei, latVal, lngVal, 0, false, null, null);
        console.log(`[Server] ✅ Position updated in DB from command reply for IMEI ${socket.imei}`);
      } catch (err) {
        console.error(`[Server] Failed to update position from command reply for IMEI ${socket.imei}:`, err.message);
      }
    }
  }
}

// ── Login ─────────────────────────────────────────────────────────────────────
function handleLogin(buf, socket, serialNumber) {
  let imei = "";
  for (let i = 4; i < 12; i++) {
    const byte = buf[i];
    imei += ((byte >> 4) & 0x0F).toString(16) + (byte & 0x0F).toString(16);
  }

  if (imei.length === 16 && imei.startsWith("0")) {
    imei = imei.substring(1);
  }

  socket.imei = imei;
  socket.lastSeen = Date.now();

  console.log(`[Server] Device login request. IMEI: ${imei}`);

  // Login ACK
  const response = Buffer.alloc(10);
  response[0] = 0x78;
  response[1] = 0x78;
  response[2] = 0x05;
  response[3] = 0x01;
  response.writeUInt16BE(serialNumber, 4);
  const crc = calculateCRC(response.slice(2, 6));
  response.writeUInt16BE(crc, 6);
  response[8] = 0x0D;
  response[9] = 0x0A;

  socket.write(response);
  console.log(`[Server] Sent Login ACK response: ${response.toString("hex").toUpperCase()}`);

  // Inicia polling de comandos pendentes para este tracker
  startCommandPolling(socket);
}

// ── Heartbeat ─────────────────────────────────────────────────────────────────
function handleHeartbeat(buf, socket, serialNumber) {
  const terminalInfo = buf[4];
  const ignition = (terminalInfo & 0x02) !== 0;
  socket.ignition = ignition;
  socket.lastSeen = Date.now();

  const voltageLevel = buf[5];
  const batteryPctMap = [0, 15, 30, 50, 70, 90, 100];
  const batteryLevel = batteryPctMap[voltageLevel] !== undefined ? batteryPctMap[voltageLevel] : 100;
  socket.batteryLevel = batteryLevel;

  const gsmLevel = buf[6];
  const signalStrength = Math.min(5, Math.max(0, gsmLevel + 1));
  socket.signalStrength = signalStrength;

  console.log(`[Server] Device heartbeat. IMEI: ${socket.imei || "unknown"}, Ignition: ${ignition ? "ON" : "OFF"}, Battery: ${batteryLevel}%, GSM: ${signalStrength}/5`);

  if (socket.imei) {
    updateTrackerHeartbeatPg(socket.imei, batteryLevel, signalStrength, ignition).catch(err => {
      console.error('[Server] Error updating heartbeat in DB:', err.message);
    });
  }

  // Heartbeat ACK
  const response = Buffer.alloc(10);
  response[0] = 0x78;
  response[1] = 0x78;
  response[2] = 0x05;
  response[3] = 0x13;
  response.writeUInt16BE(serialNumber, 4);
  const crc = calculateCRC(response.slice(2, 6));
  response.writeUInt16BE(crc, 6);
  response[8] = 0x0D;
  response[9] = 0x0A;

  socket.write(response);
  console.log(`[Server] Sent Heartbeat ACK response: ${response.toString("hex").toUpperCase()}`);
}

// ── Location ──────────────────────────────────────────────────────────────────
async function handleLocation(buf, socket, serialNumber) {
  const rawLat = buf.readUInt32BE(11);
  const rawLng = buf.readUInt32BE(15);
  const speed = buf[19];
  const courseStatus = buf.readUInt16BE(20);
  const course = courseStatus & 0x03FF;

  let latitude = rawLat / 1800000;
  let longitude = rawLng / 1800000;

  if ((courseStatus & 0x0400) === 0) latitude = -latitude;
  if ((courseStatus & 0x0800) !== 0) longitude = -longitude;

  const satellites = buf[10] & 0x0F;
  const isGpsValid = (courseStatus & 0x2000) !== 0;

  let ignition = socket.ignition || false;

  if (buf[3] === 0x22 && buf.length > 30) {
    const accStatus = buf[30];
    ignition = accStatus > 0;
    socket.ignition = ignition;
  }

  if (satellites < 3) {
    console.log(`[Server] Ignoring invalid GPS location (Satellites: ${satellites}, Valid: ${isGpsValid}). IMEI: ${socket.imei || "unknown"}`);
    return;
  }

  const year = buf[4];
  const month = buf[5];
  const day = buf[6];
  const hour = buf[7];
  const minute = buf[8];
  const second = buf[9];
  const trackerTime = `20${year.toString().padStart(2, '0')}-${month.toString().padStart(2, '0')}-${day.toString().padStart(2, '0')} ${hour.toString().padStart(2, '0')}:${minute.toString().padStart(2, '0')}:${second.toString().padStart(2, '0')} UTC`;

  console.log(`[Server] Location data received. IMEI: ${socket.imei || "unknown"} -> Lat: ${latitude.toFixed(6)}, Lng: ${longitude.toFixed(6)}, Speed: ${speed} km/h, Course: ${course}°, Ignition: ${ignition ? "ON" : "OFF"}, Time: ${trackerTime}`);

  if (socket.imei) {
    try {
      // ─── POSTGRESQL (substitui convexClient.mutation) ─────────────────────
      const result = await reportPositionPg(
        socket.imei,
        latitude,
        longitude,
        speed,
        ignition,
        socket.batteryLevel,
        socket.signalStrength
      );

      if (result.success) {
        console.log(`[Server] ✅ PostgreSQL Update OK for IMEI ${socket.imei}. TrackerID: ${result.trackerId}, VehicleID: ${result.vehicleId || "none"}`);
      } else {
        console.warn(`[Server] ⚠️  PostgreSQL Update Fail for IMEI ${socket.imei}: ${result.reason}`);
      }
    } catch (err) {
      console.error(`[Server] ❌ PostgreSQL Error:`, err.message);
    }
  } else {
    console.warn(`[Server] Warning: Received location before login from ${socket.remoteAddress}:${socket.remotePort}`);
  }

  // Location ACK
  const protocol = buf[3];
  if (protocol === 0x22 || protocol === 0x12) {
    const response = Buffer.alloc(10);
    response[0] = 0x78;
    response[1] = 0x78;
    response[2] = 0x05;
    response[3] = protocol;
    response.writeUInt16BE(serialNumber, 4);
    const crc = calculateCRC(response.slice(2, 6));
    response.writeUInt16BE(crc, 6);
    response[8] = 0x0D;
    response[9] = 0x0A;
    socket.write(response);
  }
}

// ── LBS ───────────────────────────────────────────────────────────────────────
function handleLbs(buf, socket, serialNumber) {
  console.log(`[Server] LBS packet (0x18) received from IMEI: ${socket.imei || "unknown"}`);

  const response = Buffer.alloc(10);
  response[0] = 0x78;
  response[1] = 0x78;
  response[2] = 0x05;
  response[3] = 0x18;
  response.writeUInt16BE(serialNumber, 4);
  const crc = calculateCRC(response.slice(2, 6));
  response.writeUInt16BE(crc, 6);
  response[8] = 0x0D;
  response[9] = 0x0A;
  socket.write(response);
}

// ── Send Command to Tracker ───────────────────────────────────────────────────
async function sendCommandToTracker(socket, cmd) {
  let commandStr = "";
  if (cmd.commandType === "block_engine")      commandStr = "RELAY,1#";
  else if (cmd.commandType === "unblock_engine") commandStr = "RELAY,0#";
  else if (cmd.commandType === "reset_device")   commandStr = "RESET#";
  else if (cmd.commandType === "request_location") commandStr = "WHERE#";
  else if (cmd.commandType === "set_interval")   commandStr = cmd.payload || "";
  else if (cmd.commandType === "custom")         commandStr = cmd.payload || "";

  if (!commandStr) return;

  console.log(`[Server] Sending command ${cmd.commandType} (${commandStr}) to ${socket.imei}`);

  const cmdBuf = Buffer.from(commandStr, "ascii");
  const cmdLength = 4 + cmdBuf.length + 2;
  const lenByte = 1 + 1 + cmdLength + 2 + 2;

  const packet = Buffer.alloc(3 + lenByte + 2);
  packet[0] = 0x78;
  packet[1] = 0x78;
  packet[2] = lenByte;
  packet[3] = 0x80;
  packet[4] = cmdLength;

  packet.writeUInt32BE(1, 5);
  cmdBuf.copy(packet, 9);
  packet.writeUInt16BE(1, 9 + cmdBuf.length);
  packet.writeUInt16BE(1, 9 + cmdBuf.length + 2);

  const crcData = packet.slice(2, packet.length - 4);
  const calculatedCrc = calculateCRC(crcData);
  packet.writeUInt16BE(calculatedCrc, packet.length - 4);
  packet[packet.length - 2] = 0x0D;
  packet[packet.length - 1] = 0x0A;

  socket.write(packet);

  // Marca como confirmado no PostgreSQL
  try {
    await updateCommandStatusPg(cmd.id, "confirmed");
    console.log(`[Server] ✅ Command ${cmd.id} marked as confirmed in PostgreSQL`);
  } catch (err) {
    console.error(`[Server] Error updating command status:`, err.message);
  }
}

// ── Start TCP Server ──────────────────────────────────────────────────────────
server.listen(PORT, () => {
  console.log(`[Server] ✅ TCP Server listening on port ${PORT}`);
});

// ── Express API Gateway (Sem Clerk) ──────────────────────────────────────────
const app = express();

app.use(cors({
  origin: '*',
  exposedHeaders: ['content-type']
}));

app.use(express.json());

// Servir arquivos estáticos (upload de logotipo e vídeos)
app.use('/uploads', express.static('public/uploads'));

// ── Autenticação própria (substitui Firebase Auth) ───────────────────────────
app.use('/auth', authRouter);

// Emulador da API Convex no PostgreSQL local
app.use('/api', convexEmu);

// ── Health Check Endpoint ─────────────────────────────────────────────────────
app.get('/health', async (req, res) => {
  const { pool } = await import('./db.js');
  try {
    await pool.query('SELECT 1');
    res.json({
      status: 'ok',
      db: 'postgresql',
      activeTrackers: activeSockets.size,
      timestamp: new Date().toISOString()
    });
  } catch (err) {
    res.status(500).json({ status: 'error', db: 'unreachable', error: err.message });
  }
});

app.listen(HTTP_PORT, () => {
  console.log(`[API] ✅ Servidor HTTP rodando na porta ${HTTP_PORT}`);
  console.log(`[Health] ✅ Health check disponível em http://localhost:${HTTP_PORT}/health`);
});
