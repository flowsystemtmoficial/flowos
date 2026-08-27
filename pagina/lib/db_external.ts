import { Pool } from 'pg';

const globalForPools = global as unknown as {
  barberPool: Pool | undefined;
  guardianPool: Pool | undefined;
  fitflowPool: Pool | undefined;
};

export const barberPool =
  globalForPools.barberPool ||
  new Pool({
    connectionString: process.env.BARBERFLOW_DATABASE_URL,
  });

export const guardianPool =
  globalForPools.guardianPool ||
  new Pool({
    connectionString: process.env.GUARDIAN_DATABASE_URL,
  });

export const fitflowPool =
  globalForPools.fitflowPool ||
  new Pool({
    connectionString: process.env.FITFLOW_DATABASE_URL,
  });

if (process.env.NODE_ENV !== 'production') {
  globalForPools.barberPool = barberPool;
  globalForPools.guardianPool = guardianPool;
  globalForPools.fitflowPool = fitflowPool;
}
