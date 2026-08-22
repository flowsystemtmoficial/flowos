import net from "net";

const PORT = 5000;
const HOST = "167.172.136.42";

// Obter IMEI dos argumentos ou usar o do simulador (terminando em 5) por padrão
const args = process.argv.slice(2);
const imeiString = args.length > 0 ? args[0] : "867689065672225";

// Converter IMEI string (15 dígitos) em BCD (8 bytes). O primeiro byte costuma ser preenchido com 0 se for 15 dígitos.
const paddedImei = imeiString.length % 2 !== 0 ? "0" + imeiString : imeiString;
const imeiBCD = Buffer.from(paddedImei, "hex");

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

function buildPacket(protocol, content, serial = 1) {
  const lengthByte = content.length + 5;
  const crcBuffer = Buffer.alloc(1 + 1 + content.length + 2);
  crcBuffer[0] = lengthByte;
  crcBuffer[1] = protocol;
  content.copy(crcBuffer, 2);
  crcBuffer.writeUInt16BE(serial, 2 + content.length);

  const crc = calculateCRC(crcBuffer);

  const packet = Buffer.alloc(2 + crcBuffer.length + 4);
  packet[0] = 0x78;
  packet[1] = 0x78;
  crcBuffer.copy(packet, 2);
  packet.writeUInt16BE(crc, 2 + crcBuffer.length);
  packet[packet.length - 2] = 0x0D;
  packet[packet.length - 1] = 0x0A;

  return packet;
}

const client = new net.Socket();

client.connect(PORT, HOST, () => {
  console.log(`[Simulador] Conectado ao servidor TCP em ${HOST}:${PORT}`);
  console.log(`[Simulador] Iniciando simulação para a Moto (IMEI: ${imeiString})`);

  // 1. Send Login Packet
  const loginPacket = buildPacket(0x01, imeiBCD, 1);
  client.write(loginPacket);

  // 2. Enviar Heartbeat inicial avisando que a moto ligou
  const heartbeatContent = Buffer.alloc(5);
  heartbeatContent[0] = 0x46; // ACC ON
  heartbeatContent[1] = 0x06; // Battery 100%
  heartbeatContent[2] = 0x04; // GSM Signal 4
  heartbeatContent[3] = 0x00;
  heartbeatContent[4] = 0x01;
  const heartbeatPacket = buildPacket(0x13, heartbeatContent, serial++);
  client.write(heartbeatPacket);
});

client.on("data", (data) => {
  // Ignorar os logs de ACK recebidos para não poluir o terminal,
  // ou exibir se desejar debugar a conexão.
});

// Posição inicial: Última posição conhecida da moto no Ceará (Itapipoca)
// Rota real seguindo a Avenida Paulista (ida e volta) para não andar no "meio do mato"
const route = [
  { "lat": -3.4879194444444446, "lng": -39.58116166666667 },
  { "lat": -3.48786, "lng": -39.581361666666666 },
  { "lat": -3.4878633333333333, "lng": -39.58112888888889 },
  { "lat": -3.487755, "lng": -39.581090555555555 },
  { "lat": -3.4869155555555555, "lng": -39.58079166666667 },
  { "lat": -3.4868794444444444, "lng": -39.58084 },
  { "lat": -3.4868344444444443, "lng": -39.581563333333335 },
  { "lat": -3.4868727777777777, "lng": -39.58237333333334 },
  { "lat": -3.487632222222222, "lng": -39.58188333333333 },
  { "lat": -3.487825, "lng": -39.581740555555555 },
  { "lat": -3.4878311111111113, "lng": -39.581651666666666 },
  { "lat": -3.4879427777777776, "lng": -39.58052722222222 },
  { "lat": -3.487972777777778, "lng": -39.579926666666665 },
  { "lat": -3.4878227777777777, "lng": -39.579950555555556 },
  { "lat": -3.486901111111111, "lng": -39.58025222222222 },
  { "lat": -3.48668, "lng": -39.580312222222226 },
  { "lat": -3.486632777777778, "lng": -39.58037777777778 },
  { "lat": -3.4866366666666666, "lng": -39.580641666666665 },
  { "lat": -3.4875866666666666, "lng": -39.58096722222222 },
  { "lat": -3.4878805555555554, "lng": -39.581115555555556 },
  { "lat": -3.487887222222222, "lng": -39.581181111111114 }
];

let currentWaypointIndex = 0;
let currentLat = route[0].lat;
let currentLng = route[0].lng;
let currentHeading = 90.0; // graus
let currentSpeed = 0.0; // km/h
let serial = 3;
let isStoppedAtTrafficLight = false;

// Função para calcular distância e rumo (bearing)
function calculateBearingAndDistance(lat1, lon1, lat2, lon2) {
  const R = 6371e3;
  const rad = Math.PI / 180;
  const dLat = (lat2 - lat1) * rad;
  const dLon = (lon2 - lon1) * rad;
  const a = Math.sin(dLat/2) * Math.sin(dLat/2) +
            Math.cos(lat1 * rad) * Math.cos(lat2 * rad) *
            Math.sin(dLon/2) * Math.sin(dLon/2);
  const distance = R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a));
  const y = Math.sin(dLon) * Math.cos(lat2 * rad);
  const x = Math.cos(lat1 * rad) * Math.sin(lat2 * rad) - Math.sin(lat1 * rad) * Math.cos(lat2 * rad) * Math.cos(dLon);
  const bearing = (Math.atan2(y, x) * 180 / Math.PI + 360) % 360;
  return { distance, bearing };
}

// Loop principal de simulação de física (roda a cada 1 segundo)
setInterval(() => {
  if (isStoppedAtTrafficLight) return;

  const targetPoint = route[(currentWaypointIndex + 1) % route.length];
  const { distance, bearing } = calculateBearingAndDistance(currentLat, currentLng, targetPoint.lat, targetPoint.lng);
  
  // Atualiza direção para olhar para o próximo ponto
  currentHeading = bearing;

  if (distance < 20) {
    // Chegou no cruzamento, vira para a próxima rua
    currentWaypointIndex = (currentWaypointIndex + 1) % route.length;
    // 30% de chance de parar num cruzamento/semáforo
    if (Math.random() < 0.3) {
      isStoppedAtTrafficLight = true;
      currentSpeed = 0;
      setTimeout(() => {
        isStoppedAtTrafficLight = false;
        currentSpeed = 40;
      }, 5000 + Math.random() * 5000); // Para entre 5 e 10s
    }
  } else {
    // Acelera gradativamente até 40km/h
    currentSpeed = Math.min(currentSpeed + 5, 40.0);
    
    // Calcular nova coordenada baseada no deslocamento
    const distanceKm = currentSpeed / 3600;
    const headingRad = currentHeading * (Math.PI / 180);
    const latDelta = (distanceKm * Math.cos(headingRad)) / 111.32;
    const lngDelta = (distanceKm * Math.sin(headingRad)) / (111.32 * Math.cos(currentLat * Math.PI / 180));
    
    currentLat += latDelta;
    currentLng += lngDelta;
  }
}, 1000);


// Enviar a coordenada para o servidor a cada 5 segundos (comportamento de rastreador real)
setInterval(() => {
  const locationContent = Buffer.alloc(18);

  // Data e Hora real do momento
  const now = new Date();
  locationContent[0] = now.getUTCFullYear() % 100; // Year
  locationContent[1] = now.getUTCMonth() + 1;  // Month
  locationContent[2] = now.getUTCDate();  // Day
  locationContent[3] = now.getUTCHours();  // Hour
  locationContent[4] = now.getUTCMinutes();  // Minute
  locationContent[5] = now.getUTCSeconds();  // Second

  locationContent[6] = 0xCB; // GPS length 12, satellites 11

  // Latitude (scaled by 1,800,000)
  const rawLat = Math.round(Math.abs(currentLat) * 1800000);
  locationContent.writeUInt32BE(rawLat, 7);

  // Longitude (scaled by 1,800,000)
  const rawLng = Math.round(Math.abs(currentLng) * 1800000);
  locationContent.writeUInt32BE(rawLng, 11);

  // Speed
  locationContent[15] = Math.round(currentSpeed);

  // Course & Status
  const isWest = currentLng < 0;
  const isNorth = currentLat > 0;
  // Bit 10 = North(0x0400), Bit 11 = West(0x0800), Bit 12 = GPS Valid(0x1000)
  const courseStatus = Math.round(currentHeading) % 360 | (isWest ? 0x0800 : 0) | (isNorth ? 0x0400 : 0) | 0x1000;
  locationContent.writeUInt16BE(courseStatus, 16);

  const locationPacket = buildPacket(0x12, locationContent, serial++);

  console.log(`[Simulador] Moto em movimento - Lat: ${currentLat.toFixed(6)}, Lng: ${currentLng.toFixed(6)}, Vel: ${Math.round(currentSpeed)} km/h, Dir: ${Math.round(currentHeading)}°`);
  client.write(locationPacket);
}, 5000);

// Enviar Heartbeat a cada 3 minutos para manter conexão (opcional, simulamos pacote de bateria 100%)
setInterval(() => {
  const heartbeatContent = Buffer.alloc(5);
  heartbeatContent[0] = 0x46; // Terminal status: GPRS, charging, ACC ON
  heartbeatContent[1] = 0x06; // Battery level: 6 (maps to 100%)
  heartbeatContent[2] = 0x04; // GSM signal: 4 (maps to 5/5)
  heartbeatContent[3] = 0x00; // Language
  heartbeatContent[4] = 0x01; // Extension

  const heartbeatPacket = buildPacket(0x13, heartbeatContent, serial++);
  client.write(heartbeatPacket);
}, 180000);

// Trata o Ctrl+C (quando o usuário para o script) para enviar comando de desligar ignição (ACC OFF)
process.on('SIGINT', () => {
  console.log('\n[Simulador] Recebido comando de parada. Desligando a moto (ACC OFF)...');
  const heartbeatContent = Buffer.alloc(5);
  // 0x44 = 0100 0100 em binário (Bit 1 é 0, o que significa ACC OFF)
  heartbeatContent[0] = 0x44; // Terminal status: GPRS, charging, ACC OFF
  heartbeatContent[1] = 0x06; // Battery level: 6
  heartbeatContent[2] = 0x04; // GSM signal: 4
  heartbeatContent[3] = 0x00;
  heartbeatContent[4] = 0x01;

  const heartbeatPacket = buildPacket(0x13, heartbeatContent, serial++);
  client.write(heartbeatPacket, () => {
    // Para forçar o servidor (server.js) a salvar no banco de dados Convex,
    // precisamos mandar um pacote de localização logo após o heartbeat.
    // O servidor Convex só é chamado no pacote de localização.
    const locationContent = Buffer.alloc(18);
    const now = new Date();
    locationContent[0] = now.getUTCFullYear() - 2000;
    locationContent[1] = now.getUTCMonth() + 1;
    locationContent[2] = now.getUTCDate();
    locationContent[3] = now.getUTCHours();
    locationContent[4] = now.getUTCMinutes();
    locationContent[5] = now.getUTCSeconds();
    locationContent[6] = 0xCB;
    locationContent.writeUInt32BE(Math.round(Math.abs(currentLat) * 1800000), 7);
    locationContent.writeUInt32BE(Math.round(Math.abs(currentLng) * 1800000), 11);
    locationContent[15] = 0; // Velocidade 0
    const isWest = currentLng < 0;
    const isNorth = currentLat > 0;
    const courseStatus = Math.round(currentHeading) % 360 | (isWest ? 0x0800 : 0) | (isNorth ? 0x0400 : 0) | 0x1000;
    locationContent.writeUInt16BE(courseStatus, 16);

    const locationPacket = buildPacket(0x12, locationContent, serial++);
    client.write(locationPacket, () => {
      console.log('[Simulador] Moto desligada no mapa (Posição 0km/h atualizada). Encerrando script em 500ms...');
      // Dar tempo ao servidor TCP para processar o pacote e atualizar o Convex antes de fechar o socket
      setTimeout(() => {
        client.end();
        process.exit(0);
      }, 500);
    });
  });
});

client.on("close", () => {
  console.log("[Simulador] Conexão encerrada pelo servidor.");
  process.exit();
});

client.on("error", (err) => {
  console.error("[Simulador] Erro de Socket:", err.message);
});

