#!/usr/bin/env node
// ============================================================
// create_admin.js — Cria o primeiro usuário flowos_admin
// ============================================================
// Uso:
//   node create_admin.js
// ou especifique email e senha:
//   ADMIN_EMAIL="seu@email.com" ADMIN_PASSWORD="suasenha" node create_admin.js
// ============================================================

import bcrypt from 'bcrypt';
import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const { Pool } = pg;
const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL,
});

const EMAIL    = process.env.ADMIN_EMAIL    || 'admin@flowos.com';
const PASSWORD = process.env.ADMIN_PASSWORD || 'FlowOS@2025!';
const USERNAME = process.env.ADMIN_USERNAME || 'admin';

async function main() {
  console.log('🔧 Criando usuário admin FlowOS...');
  console.log(`   Email:    ${EMAIL}`);
  console.log(`   Username: ${USERNAME}`);
  console.log(`   Senha:    (será hasheada com bcrypt)`);

  const hash = await bcrypt.hash(PASSWORD, 12);

  try {
    const result = await pool.query(
      `INSERT INTO auth_users (username, email, password_hash, role, app, created_by, needs_password_change, active)
       VALUES ($1, $2, $3, 'flowos_admin', 'flowos', 'system', false, true)
       ON CONFLICT (email) DO UPDATE SET username = $1, password_hash = $3, active = true
       RETURNING id, email, username, role`,
      [USERNAME, EMAIL, hash]
    );

    const user = result.rows[0];
    console.log('\n✅ Usuário criado/atualizado com sucesso!');
    console.log(`   ID:       ${user.id}`);
    console.log(`   Email:    ${user.email}`);
    console.log(`   Username: ${user.username}`);
    console.log(`   Role:     ${user.role}`);
    console.log('\n🔑 IMPORTANTE: Troque a senha no primeiro acesso!');
    console.log('   Via API: POST /auth/change-password');
  } catch (err) {
    if (err.code === '42P01') {
      console.error('\n❌ Tabela auth_users não existe!');
      console.error('   Execute primeiro: psql $GUARDIAN_DATABASE_URL -f prisma/auth_users.sql');
    } else {
      console.error('\n❌ Erro:', err.message);
    }
    process.exit(1);
  } finally {
    await pool.end();
  }
}

main();
