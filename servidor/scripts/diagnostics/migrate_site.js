// Script para:
// 1. Adicionar coluna site_enabled (boolean, default false) na tabela organizations do db_fitflow
// 2. Verificar as colunas existentes

import { createPool } from '../../src/db/pools.js';

// Reutilizamos a string de conexão do fitflowPool
const { fitflowPool } = await import('../src/db/pools.js').catch(() => {
  // fallback: importar direto
  return import('../src/routes/fitflow_routes.js');
});

// Conecta direto ao pool fitflow
import pg from 'pg';
const { Pool } = pg;

const pool = new Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL || 'postgresql://postgres:flowos2024@localhost:5432/db_fitflow',
});

try {
  // Verifica colunas existentes
  const cols = await pool.query(`
    SELECT column_name, data_type 
    FROM information_schema.columns 
    WHERE table_name='organizations' 
    ORDER BY column_name
  `);
  console.log('Colunas da tabela organizations:');
  cols.rows.forEach(r => console.log(' -', r.column_name, ':', r.data_type));

  // Verifica se site_enabled já existe
  const hasSite = cols.rows.some(r => r.column_name === 'site_enabled');
  if (!hasSite) {
    await pool.query(`ALTER TABLE organizations ADD COLUMN site_enabled BOOLEAN DEFAULT FALSE`);
    console.log('✅ Coluna site_enabled adicionada com sucesso!');
  } else {
    console.log('ℹ️  Coluna site_enabled já existe.');
  }
} catch (e) {
  console.error('Erro:', e.message);
} finally {
  await pool.end();
}
