import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(__dirname, '../../.env') });
import fetch from 'node-fetch';
import fs from 'fs';
import zlib from 'zlib';

const MCP_SECRET_TOKEN = process.env.MCP_SECRET_TOKEN;

async function runVpsCommand(command) {
  try {
    const response = await fetch('https://api.fgaos.com.br/mcp/exec', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${MCP_SECRET_TOKEN}`
      },
      body: JSON.stringify({
        tool: 'vps_run_command',
        arguments: { command, confirm: true }
      })
    });
    
    if (!response.ok) {
      const errText = await response.text();
      throw new Error(`HTTP error! status: ${response.status}, body: ${errText}`);
    }
    
    return await response.json();
  } catch (error) {
    console.error('Erro ao executar comando na VPS:', error.message);
    return null;
  }
}

async function uploadFile(localPath, remotePath) {
  const buffer = fs.readFileSync(localPath);
  const gzipped = zlib.gzipSync(buffer);
  const b64 = gzipped.toString('base64');
  console.log(`Upload ${path.basename(localPath)}: ${buffer.length} bytes -> ${b64.length} b64 chars`);

  const tmpFile = `/tmp/${path.basename(localPath)}_${Date.now()}`;
  const cmd = `echo -n "${b64}" > ${tmpFile}.gz.b64 && base64 -d ${tmpFile}.gz.b64 > ${tmpFile}.gz && gunzip -f ${tmpFile}.gz && mv -f ${tmpFile} ${remotePath} && rm -f ${tmpFile}.gz.b64`;

  return await runVpsCommand(cmd);
}

async function main() {
  console.log('--- 1. Enviando migration business_company_map_lead.sql ---');
  const migrationLocal = path.join(__dirname, '../migrations/business_company_map_lead.sql');
  const migrationRemote = '/root/servidor_tcp/scripts/migrations/business_company_map_lead.sql';
  await uploadFile(migrationLocal, migrationRemote);

  console.log('--- 2. Executando migration no banco db_alinhamento da VPS ---');
  // Executa psql diretamente ou via docker
  const migrationCmd = `su - postgres -c "psql -d db_alinhamento -f ${migrationRemote}" || docker exec -i postgres psql -U postgres -d db_alinhamento -f ${migrationRemote}`;
  const migRes = await runVpsCommand(migrationCmd);
  console.log('Resultado da migration:', migRes);

  console.log('--- 3. Enviando company-service.js para VPS ---');
  const companyServiceLocal = path.join(__dirname, '../../src/business/company-service.js');
  const companyServiceRemote = '/root/servidor_tcp/src/business/company-service.js';
  await uploadFile(companyServiceLocal, companyServiceRemote);

  console.log('--- 4. Enviando alinhamento_business_routes.js para VPS ---');
  const routesLocal = path.join(__dirname, '../../src/routes/alinhamento_business_routes.js');
  const routesRemote = '/root/servidor_tcp/src/routes/alinhamento_business_routes.js';
  await uploadFile(routesLocal, routesRemote);

  console.log('--- 5. Reiniciando pm2 server ---');
  const pm2Res = await runVpsCommand('pm2 restart server');
  console.log('Resultado pm2 restart:', pm2Res);
}

main();
