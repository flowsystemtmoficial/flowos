import net from "net";
import { ConvexClient } from "convex/browser";
import "dotenv/config";

// Setup Convex Client
const convexUrl = process.env.CONVEX_URL || "https://dazzling-vulture-308.convex.cloud";
const convexClient = new ConvexClient(convexUrl);

const PORT = process.env.PORT || 5000;

// GT06 CRC16 implementation
function calculateCRC(buffer) {
  let crc = 0xFFFF;
  const polynomial = 0x1021;

  for (let i = 0; i < buffer.length; i++) {
    crc ^= (buffer[i] << 8);
    for (let j = 0; j < 8; j++) {
      if ((crc & 0x8000) !== 0) {
        crc = ((crc << 1) ^ polynomial) & 0xFFFF;
      } else {
        crc = (crc << 1) & 0xFFFF;
      }
    }
  }

  return crc ^ 0xFFFF;
}

const server = net.createServer((socket) => {
  console.log(`[Server] New tracker connected from ${socket.remoteAddress}:${socket.remotePort}`);

  // Socket state
  socket.imei = null;
  socket.ignition = false;
  socket.lastSeen = Date.now();
  socket.batteryLevel = undefined;
  socket.signalStrength = undefined;

  let buffer = Buffer.alloc(0);

  socket.on("data", async (chunk) => {
    buffer = Buffer.concat([buffer, chunk]);

    while (buffer.length >= 5) {
      // Find start bits 0x78 0x78
      let startIdx = -1;
      for (let i = 0; i < buffer.length - 1; i++) {
        if (buffer[i] === 0x78 && buffer[i + 1] === 0x78) {
          startIdx = i;
          break;
        }
      }

      if (startIdx === -1) {
        // Discard buffer except last byte in case it's the start of 0x78
        buffer = buffer.slice(buffer.length - 1);
        break;
      }

      if (startIdx > 0) {
        buffer = buffer.slice(startIdx);
      }

      if (buffer.length < 5) {
        break; // Need more bytes to get the packet length
      }

      const lengthValue = buffer[2];
      const packetLength = lengthValue + 5; // Start(2) + Length(1) + LengthValue + Stop(2)

      if (buffer.length < packetLength) {
        break; // Full packet not yet received
      }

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
    if (socket.imei) {
      try {
        await convexClient.mutation("gt_trackers:setOffline", { imei: socket.imei });
        console.log(`[Server] Marked tracker IMEI ${socket.imei} as offline in database`);
      } catch (err) {
        console.error(`[Server] Error marking tracker as offline:`, err.message);
      }
    }
  });

  socket.on("error", (err) => {
    console.error(`[Server] Socket error from ${socket.imei || "unknown"} (${socket.remoteAddress}:${socket.remotePort}):`, err.message);
  });
});

async function parsePacket(buf, socket) {
  // Validate stop bits 0x0D 0x0A
  if (buf[buf.length - 2] !== 0x0D || buf[buf.length - 1] !== 0x0A) {
    console.log(`[Server] Invalid packet stop bits: ${buf.toString("hex")}`);
    return;
  }

  const protocol = buf[3];
  const serialNumber = buf.readUInt16BE(buf.length - 6);
  const receivedCrc = buf.readUInt16BE(buf.length - 4);

  // CRC is calculated from length byte to serial number byte
  const crcData = buf.slice(2, buf.length - 4);
  const calculatedCrc = calculateCRC(crcData);

  if (calculatedCrc !== receivedCrc) {
    console.log(`[Server] CRC Mismatch (Ignored). Expected: ${calculatedCrc.toString(16)}, Received: ${receivedCrc.toString(16)}`);
    // return; // <-- COMENTADO para aceitar rastreadores genéricos
  }

  switch (protocol) {
    case 0x01: // Login
      handleLogin(buf, socket, serialNumber);
      break;
    case 0x13: // Heartbeat
      handleHeartbeat(buf, socket, serialNumber);
      break;
    case 0x12: // Location
    case 0x22: // Location (alternative)
      await handleLocation(buf, socket, serialNumber);
      break;
    default:
      console.log(`[Server] Received unhandled protocol packet 0x${protocol.toString(16).toUpperCase()} from ${socket.imei || "unknown"}`);
  }
}

function handleLogin(buf, socket, serialNumber) {
  // Extract IMEI from BCD encoded 8 bytes starting at index 4
  let imei = "";
  for (let i = 4; i < 12; i++) {
    const byte = buf[i];
    imei += ((byte >> 4) & 0x0F).toString(16) + (byte & 0x0F).toString(16);
  }

  // Normalize IMEI (trim leading 0 if 16 digits)
  if (imei.length === 16 && imei.startsWith("0")) {
    imei = imei.substring(1);
  }

  socket.imei = imei;
  socket.lastSeen = Date.now();

  console.log(`[Server] Device login request. IMEI: ${imei}`);

  // Login response packet: 0x78 0x78 0x05 0x01 <serial> <crc> 0x0D 0x0A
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
}

function handleHeartbeat(buf, socket, serialNumber) {
  // Terminal Information byte is at index 4
  const terminalInfo = buf[4];
  const ignition = (terminalInfo & 0x02) !== 0; // Bit 1 = ACC (Ignition status)
  socket.ignition = ignition;
  socket.lastSeen = Date.now();

  // Parse battery voltage level (index 5)
  // Standard GT06 maps level 0 to 6
  const voltageLevel = buf[5];
  const batteryPctMap = [0, 15, 30, 50, 70, 90, 100];
  const batteryLevel = batteryPctMap[voltageLevel] !== undefined ? batteryPctMap[voltageLevel] : 100;
  socket.batteryLevel = batteryLevel;

  // Parse GSM signal strength (index 6)
  // Standard levels are usually 0x00 to 0x04. Map it to a 0-5 scale.
  const gsmLevel = buf[6];
  const signalStrength = Math.min(5, Math.max(0, gsmLevel + 1));
  socket.signalStrength = signalStrength;

  console.log(`[Server] Device heartbeat. IMEI: ${socket.imei || "unknown"}, Ignition: ${ignition ? "ON" : "OFF"}, Battery: ${batteryLevel}%, GSM: ${signalStrength}/5`);

  // Heartbeat response packet: 0x78 0x78 0x05 0x13 <serial> <crc> 0x0D 0x0A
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

async function handleLocation(buf, socket, serialNumber) {
  // Extract latitude, longitude, speed, course
  const rawLat = buf.readUInt32BE(11);
  const rawLng = buf.readUInt32BE(15);
  const speed = buf[19];
  const courseStatus = buf.readUInt16BE(20);
  const course = courseStatus & 0x03FF; // Course is the lower 10 bits

  let latitude = rawLat / 1800000;
  let longitude = rawLng / 1800000;

  // Latitude sign: (courseStatus & 0x0400) === 0 means South (negative)
  if ((courseStatus & 0x0400) === 0) {
    latitude = -latitude;
  }
  // Longitude sign: (courseStatus & 0x0800) !== 0 means West (negative)
  if ((courseStatus & 0x0800) !== 0) {
    longitude = -longitude;
  }

  const satellites = buf[10] & 0x0F;
  const isGpsValid = (courseStatus & 0x2000) !== 0; // Bit 13 is GPS Valid

  // ── Leitura de Ignição (ACC) ──────────────────────────────────────────────
  // CORREÇÃO: Não depender só do socket.ignition do último heartbeat.
  // O pacote 0x12 tem o bit ACC no byte courseStatus (bit 8 = 0x0100 em alguns firmwares).
  // Para máxima compatibilidade: priorizar leitura do pacote, com fallback para socket.ignition.
  let ignition = socket.ignition || false;

  // A ignição é lida pelo pacote de Heartbeat (0x13) ou Alarmes/Status (0x22).
  // O protocolo 0x12 carrega apenas dados de GPS puros, não alteramos o estado de ignição por ele.

  // Protocolo 0x22 (Location + LBS + Status): byte de status ACC está no offset 30
  if (buf[3] === 0x22 && buf.length > 30) {
    const accStatus = buf[30];
    ignition = accStatus > 0;
    socket.ignition = ignition;
  }

  // Filtrar posições com GPS inválido para evitar pulos de LBS de 500m
  // Alguns rastreadores enviam isGpsValid como false mesmo com 10 satélites.
  // Vamos confiar na contagem de satélites (>= 3 costuma ser GPS real).
  if (satellites < 3) {
    console.log(`[Server] Ignoring invalid GPS location (Satellites: ${satellites}, Valid: ${isGpsValid}). IMEI: ${socket.imei || "unknown"}`);
    return;
  }

  // Extrair a Data/Hora enviada pelo rastreador (UTC)
  const year = buf[4];
  const month = buf[5];
  const day = buf[6];
  const hour = buf[7];
  const minute = buf[8];
  const second = buf[9];
  const trackerTime = `20${year.toString().padStart(2, '0')}-${month.toString().padStart(2, '0')}-${day.toString().padStart(2, '0')} ${hour.toString().padStart(2, '0')}:${minute.toString().padStart(2, '0')}:${second.toString().padStart(2, '0')} UTC`;

  console.log(`[Server] Location data received. IMEI: ${socket.imei || "unknown"} -> Lat: ${latitude.toFixed(6)}, Lng: ${longitude.toFixed(6)}, Speed: ${speed} km/h, Course: ${course}°, Ignition: ${ignition ? "ON" : "OFF"}, Time: ${trackerTime}`);
  console.log(`[Server] Raw packet: ${buf.toString('hex')}`);

  if (socket.imei) {
    try {
      const mutationPayload = {
        imei: socket.imei,
        latitude,
        longitude,
        speed,
        ignition,
      };

      if (socket.batteryLevel !== undefined) {
        mutationPayload.batteryLevel = socket.batteryLevel;
      }
      if (socket.signalStrength !== undefined) {
        mutationPayload.signalStrength = socket.signalStrength;
      }

      const result = await convexClient.mutation("gt_trackers:reportPosition", mutationPayload);

      if (result.success) {
        console.log(`[Server] Convex Update Success for IMEI ${socket.imei}. Tracker ID: ${result.trackerId}, Vehicle ID: ${result.vehicleId || "none"}`);
      } else {
        console.warn(`[Server] Convex Update Fail for IMEI ${socket.imei}: ${result.reason}`);
      }
    } catch (err) {
      console.error(`[Server] Convex Mutation Error:`, err.message);
    }
  } else {
    console.warn(`[Server] Warning: Received location before login from ${socket.remoteAddress}:${socket.remotePort}`);
  }

  // Responder com ACK para pacotes de Localização/Alarme para limpar o buffer do rastreador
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
    // console.log(`[Server] Sent Location ACK response: ${response.toString("hex").toUpperCase()}`);
  }
}

server.listen(PORT, () => {
  console.log(`[Server] TCP Server listening on port ${PORT}`);
});
