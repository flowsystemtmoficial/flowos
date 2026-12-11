import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const pool = new pg.Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL
});

async function main() {
  const imei = '867689065633044';
  console.log(`Buscando dados de ignição para o IMEI: ${imei}...`);
  
  try {
    // 1. Busca o rastreador
    const trackerRes = await pool.query(
      'SELECT id, vehicle_id, imei, model, status, last_ignition, last_seen_at FROM gt_trackers WHERE imei = $1',
      [imei]
    );
    
    if (trackerRes.rows.length === 0) {
      console.log('Rastreador não encontrado com esse IMEI.');
      return;
    }
    
    const tracker = trackerRes.rows[0];
    console.log('Rastreador encontrado:', tracker);
    
    if (!tracker.vehicle_id) {
      console.log('Este rastreador não possui veículo vinculado no momento.');
    }
    
    // 2. Busca quantidade total de alertas de ignição criados nos últimos 7 dias
    const alertsSummary = await pool.query(
      `SELECT alert_type, COUNT(*) as qtd 
       FROM gt_alerts 
       WHERE tracker_id = $1 
         AND created_at >= NOW() - INTERVAL '7 days'
       GROUP BY alert_type`,
      [tracker.id]
    );
    
    console.log('\nAlertas de ignição nos últimos 7 dias:');
    if (alertsSummary.rows.length === 0) {
      console.log('Nenhum alerta encontrado nos últimos 7 dias.');
    } else {
      for (const row of alertsSummary.rows) {
        console.log(`- ${row.alert_type}: ${row.qtd}`);
      }
    }
    
    // 3. Detalhe dos últimos 30 alertas para ver o padrão
    const latestAlerts = await pool.query(
      `SELECT created_at, alert_type, latitude, longitude, speed 
       FROM gt_alerts 
       WHERE tracker_id = $1 
       ORDER BY created_at DESC 
       LIMIT 30`,
      [tracker.id]
    );
    
    console.log('\nÚltimos 30 alertas gerados para este dispositivo:');
    for (const alert of latestAlerts.rows) {
      console.log(`- Horário: ${alert.created_at.toISOString()} | Tipo: ${alert.alert_type} | Lat: ${alert.latitude} | Lng: ${alert.longitude} | Vel: ${alert.speed} km/h`);
    }

    // 4. Buscar histórico recente de posições para ver se há oscilação rápida (menos de 5 minutos)
    const recentHistory = await pool.query(
      `SELECT timestamp, ignition, speed 
       FROM gt_history 
       WHERE tracker_id = $1 
       ORDER BY timestamp DESC 
       LIMIT 50`,
      [tracker.id]
    );

    console.log('\nÚltimas 50 posições gravadas no histórico:');
    for (const hist of recentHistory.rows) {
      console.log(`- Horário: ${hist.timestamp.toISOString()} | Ignição: ${hist.ignition ? 'LIGADA' : 'DESLIGADA'} | Vel: ${hist.speed} km/h`);
    }

  } catch (err) {
    console.error('Erro na execução:', err.message);
  } finally {
    await pool.end();
  }
}

main();
