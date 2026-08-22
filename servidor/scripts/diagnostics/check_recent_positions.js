// check_recent_positions.js — Script rápido para verificar recepção de posições no banco
import dotenv from 'dotenv';
import pg from 'pg';

dotenv.config();

const { Pool } = pg;
const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL,
});

async function main() {
  console.log('🔍 Buscando posições salvas nos últimos 15 minutos...');
  try {
    const res = await pool.query(`
      SELECT t.imei, ST_Y(h.location) AS latitude, ST_X(h.location) AS longitude, h.speed, h.ignition, h.created_at
      FROM gt_history h
      JOIN gt_trackers t ON t.id = h.tracker_id
      WHERE h.created_at > NOW() - INTERVAL '15 minutes'
      ORDER BY h.created_at DESC
      LIMIT 10;
    `);

    if (res.rows.length === 0) {
      console.log('⚠️ Nenhuma posição salva nos últimos 15 minutos.');

      // Últimas 5 posições do banco independente de quando foram salvas
      const lastThree = await pool.query(`
        SELECT t.imei, ST_Y(h.location) AS latitude, ST_X(h.location) AS longitude, h.speed, h.ignition, h.created_at
        FROM gt_history h
        JOIN gt_trackers t ON t.id = h.tracker_id
        ORDER BY h.created_at DESC
        LIMIT 5;
      `);

      if (lastThree.rows.length > 0) {
        console.log('\nÚltimas posições registradas no banco (histórico geral):');
        console.table(lastThree.rows);
      } else {
        console.log('\n❌ Nenhuma posição registrada no banco de dados ainda.');
      }
    } else {
      console.log('✅ Posições recebidas recentemente:');
      console.table(res.rows);
    }
  } catch (err) {
    console.error('❌ Erro ao consultar banco:', err.message);
  } finally {
    await pool.end();
  }
}

main();
