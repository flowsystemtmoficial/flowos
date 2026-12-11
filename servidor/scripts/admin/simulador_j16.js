import net from "net";

const PORT = 5000;
const HOST = "167.172.136.42";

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

// Build a GT06 packet (Start 0x78 0x78)
function buildPacket(protocol, content, serial = 1) {
  const lengthByte = content.length + 5; // protocol(1) + content + serial(2) + crc(2)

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
  console.log(`[Simulator] Connected to TCP server at ${HOST}:${PORT}`);

  // 1. Send Login Packet
  const imeiBCD = Buffer.from("0123456789012345", "hex"); // IMEI: 123456789012345
  const loginPacket = buildPacket(0x01, imeiBCD, 1);

  console.log(`[Simulator] Sending Login Packet (IMEI: 123456789012345): ${loginPacket.toString("hex").toUpperCase()}`);
  client.write(loginPacket);
});

client.on("data", (data) => {
  console.log(`[Simulator] Received response from server: ${data.toString("hex").toUpperCase()}`);
});

// Send Heartbeat Packet after 1.5 seconds
setTimeout(() => {
  const heartbeatContent = Buffer.alloc(5);
  heartbeatContent[0] = 0x46; // Terminal status: GPRS, charging, ACC ON
  heartbeatContent[1] = 0x05; // Battery level: 5 (maps to 90%)
  heartbeatContent[2] = 0x03; // GSM signal: 3 (maps to 4/5)
  heartbeatContent[3] = 0x00; // Language
  heartbeatContent[4] = 0x01; // Extension

  const heartbeatPacket = buildPacket(0x13, heartbeatContent, 2);
  console.log(`[Simulator] Sending Heartbeat Packet (ACC: ON, Battery: 90%, GSM: 4/5): ${heartbeatPacket.toString("hex").toUpperCase()}`);
  client.write(heartbeatPacket);
}, 1500);

// Simulated starting coordinates (São Paulo, Brazil)
let currentLat = -23.550520;
let currentLng = -46.633308;
let currentSpeed = 60;
let currentCourse = 90;
let serial = 3;

// Send Location Packet periodically to simulate movement
setTimeout(() => {
  console.log("[Simulator] Starting movement simulation. Sending updates every 5 seconds...");

  setInterval(() => {
    // Increment coordinates slightly to simulate driving (moving northeast)
    currentLat += 0.00012;
    currentLng += 0.00015;

    // Vary speed and direction slightly
    currentSpeed = 45 + Math.floor(Math.random() * 25); // 45 to 70 km/h
    currentCourse = (currentCourse + 8) % 360;

    const locationContent = Buffer.alloc(18);

    // Date Time (YY MM DD HH MM SS) -> 26-07-01 00:00:00 (simulate current date or static time)
    locationContent[0] = 26; // Year
    locationContent[1] = 7;  // Month
    locationContent[2] = 1;  // Day
    locationContent[3] = 0;  // Hour
    locationContent[4] = 0;  // Minute
    locationContent[5] = 0;  // Second

    // GPS length & satellites
    locationContent[6] = 0xCB; // GPS length 12, satellites 11

    // Latitude (scaled by 1,800,000)
    const rawLat = Math.round(Math.abs(currentLat) * 1800000);
    locationContent.writeUInt32BE(rawLat, 7);

    // Longitude (scaled by 1,800,000)
    const rawLng = Math.round(Math.abs(currentLng) * 1800000);
    locationContent.writeUInt32BE(rawLng, 11);

    // Speed
    locationContent[15] = currentSpeed;

    // Course & Status (West longitude is set to 0x0800, South latitude is set to 0x0400 if North, otherwise 0)
    const isWest = currentLng < 0;
    const isNorth = currentLat > 0;
    const courseStatus = currentCourse | (isWest ? 0x0800 : 0) | (isNorth ? 0x0400 : 0) | 0x1000;
    locationContent.writeUInt16BE(courseStatus, 16);

    const locationPacket = buildPacket(0x12, locationContent, serial++);

    console.log(`[Simulator] Sending Location Packet (Lat: ${currentLat.toFixed(6)}, Lng: ${currentLng.toFixed(6)}, Speed: ${currentSpeed} km/h, Course: ${currentCourse}°): Serial ${serial - 1}`);
    client.write(locationPacket);
  }, 5000);
}, 3000);

client.on("close", () => {
  console.log("[Simulator] Connection closed by server");
});

client.on("error", (err) => {
  console.error("[Simulator] Socket error:", err.message);
});
