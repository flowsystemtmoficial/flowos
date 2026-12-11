import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const pool = new pg.Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL
});

async function main() {
  const imei = '867689065700637';
  console.log(`Buscando dados para o IMEI: ${imei}...`);
  
  try {
    // 1. Busca o rastreador
    const trackerRes = await pool.query(
      'SELECT id, vehicle_id, imei, model, status, last_speed, last_seen_at, last_ignition FROM gt_trackers WHERE imei = $1',
      [imei]
    );
    
    if (trackerRes.rows.length === 0) {
      console.log('Rastreador não encontrado com esse IMEI.');
      return;
    }
    
    const tracker = trackerRes.rows[0];
    console.log('Rastreador encontrado:', tracker);
    
    // 2. Busca histórico do dia 21/08/2026 (ontem)
    const historyRes = await pool.query(
      `SELECT timestamp, speed, ignition, alert_type 
       FROM gt_history 
       WHERE tracker_id = $1 
         AND timestamp >= '2026-08-20 00:00:00-03' 
         AND timestamp <= '2026-08-22 23:59:59-03' 
       ORDER BY timestamp ASC`,
      [tracker.id]
    );
    
    console.log(`\nHistórico de ontem (21/08/2026): ${historyRes.rows.length} pings encontrados.`);
    
    if (historyRes.rows.length > 0) {
      let maxSpeedRecorded = 0;
      let ignitionOffCount = 0;
      let totalPings = historyRes.rows.length;
      let nonZeroSpeeds = 0;
      
      for (const row of historyRes.rows) {
        if (row.speed > maxSpeedRecorded) {
          maxSpeedRecorded = row.speed;
        }
        if (!row.ignition) {
          ignitionOffCount++;
        }
        if (row.speed > 0) {
          nonZeroSpeeds++;
        }
      }
      
      console.log(`Velocidade máxima registrada no histórico ontem: ${maxSpeedRecorded} km/h`);
      console.log(`Pings com ignição ligada: ${totalPings - ignitionOffCount}`);
      console.log(`Pings com ignição desligada (velocidade forçada a zero): ${ignitionOffCount}`);
      console.log(`Pings com velocidade > 0: ${nonZeroSpeeds}`);
      
      // Amostra de pings com maiores velocidades
      console.log('\nTop 10 pings de maior velocidade ontem:');
      const topPings = [...historyRes.rows]
        .sort((a, b) => b.speed - a.speed)
        .slice(0, 10);
      
      for (const ping of topPings) {
        console.log(`- Horário: ${ping.timestamp.toISOString()} | Velocidade: ${ping.speed.toFixed(1)} km/h | Ignição: ${ping.ignition ? 'LIGADA' : 'DESLIGADA'} | Alerta: ${ping.alert_type || 'Nenhum'}`);
      }
    }
    
    // 3. Busca viagens dos últimos dias
    const tripsRes = await pool.query(
      `SELECT id, start_time, end_time, distance, max_speed, status 
       FROM gt_trips 
       WHERE tracker_id = $1 
         AND start_time >= '2026-08-20 00:00:00-03' 
         AND start_time <= '2026-08-22 23:59:59-03' 
       ORDER BY start_time ASC`,
      [tracker.id]
    );
    
    console.log(`\nViagens iniciadas ontem (21/08/2026): ${tripsRes.rows.length} viagens.`);
    for (const trip of tripsRes.rows) {
      console.log(`- Viagem ID: ${trip.id}`);
      console.log(`  Início: ${trip.start_time.toISOString()} | Fim: ${trip.end_time ? trip.end_time.toISOString() : 'Em andamento'}`);
      console.log(`  Distância: ${(trip.distance / 1000).toFixed(2)} km | Vel. Máxima da Viagem: ${trip.max_speed} km/h | Status: ${trip.status}`);
    }

  } catch (err) {
    console.error('Erro na execução:', err.message);
  } finally {
    await pool.end();
  }
}

main();
