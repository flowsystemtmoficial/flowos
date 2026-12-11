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

async function main() {
  console.log('--- Enviando auth.js compactado para a VPS ---');
  const localFile = path.join(__dirname, '../../src/auth.js');
  const buffer = fs.readFileSync(localFile);
  const gzipped = zlib.gzipSync(buffer);
  const b64 = gzipped.toString('base64');
  console.log(`Original: ${buffer.length} bytes -> Gzipped Base64: ${b64.length} chars`);

  const remotePath = '/root/servidor_tcp/src/auth.js';
  const cmd = `echo -n "${b64}" > /tmp/auth.gz.b64 && base64 -d /tmp/auth.gz.b64 > /tmp/auth.gz && gunzip -f /tmp/auth.gz && mv -f /tmp/auth ${remotePath} && rm -f /tmp/auth.gz.b64`;

  const res = await runVpsCommand(cmd);
  console.log('Resultado do deploy auth.js:', res);

  console.log('--- Reiniciando pm2 server ---');
  const pm2Res = await runVpsCommand('pm2 restart server');
  console.log('Resultado pm2 restart:', pm2Res);
}

main();
