import pg from 'pg';
import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
import { execSync } from 'child_process';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

dotenv.config({ path: path.join(__dirname, '../../.env') });

const { Pool } = pg;

const API_FALLBACKS = [
  process.env.FLOWOS_API_URL,
  'https://api.fgaos.com.br',
  'http://167.172.136.42:4000',
].filter(Boolean);

function printOrgs(rows) {
  rows.forEach((row) => {
    if (row.slug && row.name) {
      console.log(`${row.slug}|${row.name}`);
    }
  });
}

async function fetchFromLocalDb() {
  if (!process.env.FITFLOW_DATABASE_URL) {
    return null;
  }

  const pool = new Pool({
    connectionString: process.env.FITFLOW_DATABASE_URL,
  });

  try {
    const { rows } = await pool.query(
      "SELECT slug, name FROM organizations WHERE status = 'active' ORDER BY name ASC"
    );
    return rows.length > 0 ? rows : null;
  } finally {
    await pool.end();
  }
}

function curlJson(url, method = 'GET', body = null) {
  const bodyArg = body ? `-d '${JSON.stringify(body)}'` : '';
  const methodArg = method === 'POST' ? '-X POST' : '';
  const headers =
    method === 'POST'
      ? '-H "Content-Type: application/json" -H "X-App-Flavor: fitflow"'
      : '';
  const raw = execSync(
    `curl -k -L -s -f ${methodArg} ${headers} ${bodyArg} "${url}"`,
    {
      encoding: 'utf8',
      timeout: 15000,
      stdio: ['ignore', 'pipe', 'pipe'],
    }
  );
  return JSON.parse(raw);
}

function fetchFromRestApi(baseUrl) {
  const url = `${baseUrl.replace(/\/$/, '')}/api/fitflow/organizations`;
  const data = curlJson(url);
  const organizations = data.organizations || [];
  return organizations.length > 0 ? organizations : null;
}

function fetchFromConvexApi(baseUrl) {
  const url = `${baseUrl.replace(/\/$/, '')}/api/query`;
  const data = curlJson(url, 'POST', { path: 'organizations:list', args: {} });
  const organizations = (data.value || [])
    .map((org) => ({
      slug: org.slug || org.subdomain,
      name: org.name || org.appName || org.slug,
    }))
    .filter((org) => org.slug);
  return organizations.length > 0 ? organizations : null;
}

async function main() {
  try {
    const localRows = await fetchFromLocalDb();
    if (localRows) {
      printOrgs(localRows);
      return;
    }
  } catch (err) {
    // Continua para a API da VPS
  }

  for (const apiUrl of API_FALLBACKS) {
    try {
      const restRows = fetchFromRestApi(apiUrl);
      if (restRows) {
        printOrgs(restRows);
        return;
      }
    } catch (err) {
      // Tenta Convex API
    }

    try {
      const convexRows = fetchFromConvexApi(apiUrl);
      if (convexRows) {
        printOrgs(convexRows);
        return;
      }
    } catch (err) {
      // Tenta a próxima URL
    }
  }

  console.error('Não foi possível listar organizações (banco local nem VPS).');
  process.exit(1);
}

main();
