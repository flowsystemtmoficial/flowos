import { pool } from './src/db.js';

async function run() {
  try {
    console.log("=== INICIANDO ANÁLISE DE DADOS DO BANCO ===");
    
    // 1. Buscar o cliente com email 'gabriel2026' ou similar
    const clientRes = await pool.query(
      "SELECT * FROM gt_clients WHERE email LIKE '%gabriel2026%' OR name LIKE '%gabriel2026%'"
    );
    
    if (clientRes.rows.length === 0) {
      console.log("Nenhum cliente encontrado com 'gabriel2026'. Buscando na tabela auth_users...");
      const userRes = await pool.query(
        "SELECT * FROM auth_users WHERE email LIKE '%gabriel2026%' OR username LIKE '%gabriel2026%'"
      );
      console.log("Auth users encontrados:", userRes.rows);
      if (userRes.rows.length > 0) {
        const email = userRes.rows[0].email;
        const clientRes2 = await pool.query("SELECT * FROM gt_clients WHERE email = $1", [email]);
        console.log("Clientes correspondentes ao email de auth:", clientRes2.rows);
        clientRes.rows = clientRes2.rows;
      }
    } else {
      console.log("Clientes encontrados:", clientRes.rows);
    }
    
    if (clientRes.rows.length === 0) {
      console.log("Nenhum cliente encontrado. Abortando.");
      process.exit(1);
    }
    
    const client = clientRes.rows[0];
    const clientId = client.id;
    console.log(`Cliente selecionado: ID=${clientId}, Nome=${client.name}, Email=${client.email}`);
    
    // 2. Buscar veículos deste cliente
    const vehiclesRes = await pool.query(
      "SELECT * FROM gt_vehicles WHERE client_id = $1",
      [clientId]
    );
    console.log(`Veículos encontrados (${vehiclesRes.rows.length}):`);
    for (const v of vehiclesRes.rows) {
      console.log(`- ID=${v.id}, Placa=${v.plate}, Marca=${v.brand}, Modelo=${v.model}`);
    }
    
    if (vehiclesRes.rows.length === 0) {
      console.log("Nenhum veículo encontrado para este cliente. Abortando.");
      process.exit(1);
    }
    
    const vehicle = vehiclesRes.rows[0];
    const vehicleId = vehicle.id;
    
    // 3. Buscar viagens (trips) de hoje para este veículo
    // Hoje, horário local de início (2026-08-13T00:00:00)
    // Vamos pegar o início do dia de hoje (13 de Agosto de 2026)
    const todayStr = '2026-08-13';
    const startOfDay = new Date(todayStr + 'T00:00:00Z');
    const endOfDay = new Date(todayStr + 'T23:59:59Z');
    
    console.log(`\nFiltrando viagens entre ${startOfDay.toISOString()} e ${endOfDay.toISOString()}`);
    
    const tripsRes = await pool.query(
      "SELECT * FROM gt_trips WHERE vehicle_id = $1 AND start_time >= $2 AND start_time <= $3 ORDER BY start_time ASC",
      [vehicleId, startOfDay, endOfDay]
    );
    
    console.log(`\nTrips de hoje encontradas (${tripsRes.rows.length}):`);
    let totalTripDistanceMeters = 0;
    for (const t of tripsRes.rows) {
      const distKm = (t.distance / 1000).toFixed(2);
      console.log(`- Trip ID=${t.id}: Início=${t.start_time.toISOString()}, Fim=${t.end_time ? t.end_time.toISOString() : 'Em curso'}, Distância=${t.distance}m (${distKm} km), MaxSpeed=${t.max_speed} km/h`);
      totalTripDistanceMeters += parseFloat(t.distance || 0);
    }
    console.log(`Soma da distância das viagens (trips): ${(totalTripDistanceMeters / 1000).toFixed(2)} km`);
    
    // 4. Buscar histórico de pontos (gt_history_readable) de hoje
    const historyRes = await pool.query(
      `SELECT latitude, longitude, speed, timestamp 
       FROM gt_history_readable 
       WHERE vehicle_id = $1 AND timestamp >= $2 AND timestamp <= $3 
       ORDER BY timestamp ASC`,
      [vehicleId, startOfDay, endOfDay]
    );
    
    console.log(`\nPontos de histórico hoje: ${historyRes.rows.length}`);
    
    // Calcular a distância do dia usando a mesma lógica do frontend (Haversine em km)
    let totalDistanceKm = 0;
    const points = historyRes.rows;
    for (let i = 0; i < points.length - 1; i++) {
      const p1 = points[i];
      const p2 = points[i + 1];
      
      const lat1 = parseFloat(p1.latitude);
      const lng1 = parseFloat(p1.longitude);
      const lat2 = parseFloat(p2.latitude);
      const lng2 = parseFloat(p2.longitude);
      
      const p = 0.017453292519943295; // Math.PI / 180
      const a = 0.5 - Math.cos((lat2 - lat1) * p)/2 + 
            Math.cos(lat1 * p) * Math.cos(lat2 * p) * 
            (1 - Math.cos((lng2 - lng1) * p))/2;
      const d = 12742 * Math.asin(Math.sqrt(a)); // R = 6371 km
      
      if (d < 50.0 && (parseFloat(p1.speed) > 3.0 || parseFloat(p2.speed) > 3.0)) { 
        totalDistanceKm += d;
      }
    }
    
    console.log(`Distância total calculada por Haversine (Pontos de Histórico): ${totalDistanceKm.toFixed(2)} km`);
    
    // Vamos listar os primeiros e os últimos pontos do dia para ver a diferença
    if (points.length > 0) {
      console.log(`\nPrimeiro ponto: Lat=${points[0].latitude}, Lng=${points[0].longitude}, Speed=${points[0].speed}, Time=${points[0].timestamp.toISOString()}`);
      console.log(`Último ponto: Lat=${points[points.length-1].latitude}, Lng=${points[points.length-1].longitude}, Speed=${points[points.length-1].speed}, Time=${points[points.length-1].timestamp.toISOString()}`);
    }
    
    process.exit(0);
  } catch (err) {
    console.error("Erro na execução do script:", err);
    process.exit(1);
  }
}

run();
