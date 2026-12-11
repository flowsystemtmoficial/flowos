/**
 * Server-Sent Events hub for real-time tracker position updates.
 * Clients subscribe per vehicle_id; reportPositionPg emits after each ping.
 */

const clients = new Map(); // vehicleId -> Set<res>

export function subscribeTrackerSse(res, vehicleIds) {
  for (const vehicleId of vehicleIds) {
    if (!clients.has(vehicleId)) {
      clients.set(vehicleId, new Set());
    }
    clients.get(vehicleId).add(res);
  }

  res.on('close', () => {
    for (const vehicleId of vehicleIds) {
      clients.get(vehicleId)?.delete(res);
    }
  });
}

export function emitTrackerUpdate(vehicleId, payload) {
  const subs = clients.get(vehicleId);
  if (!subs || subs.size === 0) return;

  const data = JSON.stringify(payload);
  for (const res of subs) {
    try {
      res.write(`data: ${data}\n\n`);
    } catch {
      subs.delete(res);
    }
  }
}

export function getSseClientCount() {
  let total = 0;
  for (const subs of clients.values()) {
    total += subs.size;
  }
  return total;
}
