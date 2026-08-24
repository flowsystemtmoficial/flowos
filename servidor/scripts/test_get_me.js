import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
import { fitflowQueries } from '../src/routes/fitflow_routes.js';
import jwt from 'jsonwebtoken';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

dotenv.config({ path: '/home/dass/Desktop/fgaos/servidor/.env' });

const JWT_SECRET = process.env.JWT_SECRET || 'CHANGE_ME_IN_PRODUCTION';

async function run() {
  const adminToken = jwt.sign(
    { sub: 3, email: 'admin@example.com', role: 'admin', app: 'fitflow' },
    JWT_SECRET
  );

  const req = {
    headers: {
      authorization: `Bearer ${adminToken}`,
      'x-org-slug': 'irongym',
    },
    body: {
      path: 'members:getMe',
      args: {}
    }
  };

  const result = await fitflowQueries['members:getMe'](req, {});
  console.log('Result for admin@example.com:', JSON.stringify(result, null, 2));
  process.exit(0);
}

run().catch(console.error);
