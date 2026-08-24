import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
import jwt from 'jsonwebtoken';
import bcrypt from 'bcrypt';
import { fitflowQueries, fitflowMutations } from '../src/routes/fitflow_routes.js';
import { pool } from '../src/db.js';
import { fitflowPool } from '../src/db_fitflow.js';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

dotenv.config({ path: '/home/dass/Desktop/fgaos/servidor/.env' });

const JWT_SECRET = process.env.JWT_SECRET || 'CHANGE_ME_IN_PRODUCTION';

async function assert(condition, message) {
  if (!condition) {
    console.error(`❌ FAILED: ${message}`);
    process.exit(1);
  } else {
    console.log(`✅ PASSED: ${message}`);
  }
}

async function runTests() {
  console.log('=== STARTING MULTI-TENANT ISOLATION TESTS ===\n');

  // Seed / Reset passwords for testing to ensure correct password validation
  console.log('Seeding test user passwords...');
  const passwordHash = await bcrypt.hash('password123', 10);
  await pool.query(
    'UPDATE auth_users SET password_hash = $1 WHERE email IN ($2, $3, $4)',
    [passwordHash, 'student@example.com', 'admin@example.com', 'multi@example.com']
  );
  console.log('Passwords seeded successfully.\n');

  // Test case 1: checkLoginStatus for student@example.com (only in irongym)
  console.log('Test Case 1: checkLoginStatus for single-org student');
  
  // 1a. Query with irongym slug/subdomain
  const res1a = await fitflowQueries['auth:checkLoginStatus'](
    { headers: {} },
    { email: 'student@example.com', subdomain: 'irongym' }
  );
  await assert(res1a.exists === true, 'student@example.com should exist in irongym');
  await assert(res1a.multiple === false, 'student@example.com should not have multiple accounts in irongym');
  await assert(res1a.accounts.length === 1, 'student@example.com should return exactly 1 account');

  // 1b. Query with goldgym slug/subdomain
  const res1b = await fitflowQueries['auth:checkLoginStatus'](
    { headers: {} },
    { email: 'student@example.com', subdomain: 'goldgym' }
  );
  await assert(res1b.exists === false, 'student@example.com should NOT exist in goldgym');
  await assert(res1b.accounts.length === 0, 'student@example.com should return 0 accounts for goldgym');

  console.log('\n----------------------------------------\n');

  // Test Case 2: checkLoginStatus for multi@example.com (in both irongym and goldgym)
  console.log('Test Case 2: checkLoginStatus for multi-org user');

  // 2a. Global query (no subdomain or fitflow)
  const res2a = await fitflowQueries['auth:checkLoginStatus'](
    { headers: {} },
    { email: 'multi@example.com', subdomain: 'fitflow' }
  );
  await assert(res2a.exists === true, 'multi@example.com should exist globally');
  await assert(res2a.multiple === true, 'multi@example.com should have multiple accounts globally');
  await assert(res2a.accounts.length === 2, 'multi@example.com should return exactly 2 accounts globally');

  // 2b. Query with irongym slug/subdomain
  const res2b = await fitflowQueries['auth:checkLoginStatus'](
    { headers: {} },
    { email: 'multi@example.com', subdomain: 'irongym' }
  );
  await assert(res2b.exists === true, 'multi@example.com should exist in irongym');
  await assert(res2b.multiple === false, 'multi@example.com should not have multiple accounts when filtered by irongym');
  await assert(res2b.accounts.length === 1, 'multi@example.com should return 1 account when filtered by irongym');

  // 2c. Query with goldgym slug/subdomain
  const res2c = await fitflowQueries['auth:checkLoginStatus'](
    { headers: {} },
    { email: 'multi@example.com', subdomain: 'goldgym' }
  );
  await assert(res2c.exists === true, 'multi@example.com should exist in goldgym');
  await assert(res2c.multiple === false, 'multi@example.com should not have multiple accounts when filtered by goldgym');
  await assert(res2c.accounts.length === 1, 'multi@example.com should return 1 account when filtered by goldgym');

  console.log('\n----------------------------------------\n');

  // Test Case 3: auth:login isolation checks
  console.log('Test Case 3: auth:login isolation checks');

  // 3a. Logging into the correct org (irongym)
  try {
    const loginRes = await fitflowMutations['auth:login'](
      { headers: {} },
      { email: 'student@example.com', password: 'password123', subdomain: 'irongym' }
    );
    await assert(loginRes.token !== undefined, 'Login should succeed for student@example.com in irongym');
  } catch (err) {
    await assert(false, `Login failed unexpectedly: ${err.message}`);
  }

  // 3b. Logging into the WRONG org (goldgym)
  try {
    await fitflowMutations['auth:login'](
      { headers: {} },
      { email: 'student@example.com', password: 'password123', subdomain: 'goldgym' }
    );
    await assert(false, 'Login should have failed for student@example.com in goldgym');
  } catch (err) {
    await assert(
      err.message === 'Sua conta não possui permissão para acessar esta organização.',
      `Login failed with expected error. Got: ${err.message}`
    );
  }

  console.log('\n----------------------------------------\n');

  // Test Case 4: auth:me validation check
  console.log('Test Case 4: auth:me validation check');

  // Let's create mock JWT tokens for our requests
  const studentToken = jwt.sign(
    { sub: 2, email: 'student@example.com', role: 'student', app: 'fitflow' },
    JWT_SECRET
  );

  // 4a. Accessing without White Label header (main app)
  const req4a = {
    headers: { authorization: `Bearer ${studentToken}` },
  };
  const meRes4a = await fitflowQueries['auth:me'](req4a, {});
  await assert(meRes4a !== null && meRes4a.email === 'student@example.com', 'Accessing from main app should succeed');

  // 4b. Accessing with the correct White Label header (irongym)
  const req4b = {
    headers: {
      authorization: `Bearer ${studentToken}`,
      'x-org-slug': 'irongym',
    },
  };
  const meRes4b = await fitflowQueries['auth:me'](req4b, {});
  await assert(meRes4b !== null && meRes4b.email === 'student@example.com', 'Accessing with matching White Label header should succeed');

  // 4c. Accessing with the WRONG White Label header (goldgym)
  const req4c = {
    headers: {
      authorization: `Bearer ${studentToken}`,
      'x-org-slug': 'goldgym',
    },
  };
  const meRes4c = await fitflowQueries['auth:me'](req4c, {});
  await assert(meRes4c === null, 'Accessing with mismatching White Label header should be blocked (return null)');

  console.log('\n=== ALL MULTI-TENANT ISOLATION TESTS PASSED ===\n');
  process.exit(0);
}

runTests().catch(err => {
  console.error('Test execution failed:', err);
  process.exit(1);
});
