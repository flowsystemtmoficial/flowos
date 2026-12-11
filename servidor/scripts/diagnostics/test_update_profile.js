import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

// Fitflow Database
const fitflowPool = new pg.Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL
});

async function main() {
  try {
    const email = 'admin@example.com';
    const imageStorageId = 'test_image_123.jpg';
    const photoUrl = `http://localhost:4000/uploads/${imageStorageId}`;

    console.log('Original user record:');
    const before = await fitflowPool.query('SELECT id, name, email, photo_url FROM users WHERE email = $1', [email]);
    console.log(before.rows[0]);

    console.log('Running UPDATE users...');
    await fitflowPool.query('UPDATE users SET photo_url = $1 WHERE email = $2', [photoUrl, email]);

    console.log('After update user record:');
    const after = await fitflowPool.query('SELECT id, name, email, photo_url FROM users WHERE email = $1', [email]);
    console.log(after.rows[0]);

    // Restore to null
    await fitflowPool.query('UPDATE users SET photo_url = null WHERE email = $2', [email]);
    console.log('Restored to null.');

  } catch (err) {
    console.error(err);
  } finally {
    await fitflowPool.end();
  }
}

main();
