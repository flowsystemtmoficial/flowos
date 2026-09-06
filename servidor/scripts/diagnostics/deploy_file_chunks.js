import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(__dirname, '../../.env') });
import fetch from 'node-fetch';
import fs from 'fs';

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
        arguments: {
          command: command
        }
      })
    });
    
    if (!response.ok) {
      const errText = await response.text();
      throw new Error(`HTTP error! status: ${response.status}, body: ${errText}`);
    }
    
    const result = await response.json();
    return result;
  } catch (error) {
    console.error('Erro ao executar comando na VPS:', error.message);
    return null;
  }
}

async function main() {
  const localPath = '/home/dass/Desktop/fgaos/servidor/src/routes/fitflow_routes.js';
  const remotePath = '/root/servidor_tcp/src/routes/fitflow_routes.js';

  console.log(`Lendo arquivo local: ${localPath}`);
  const content = fs.readFileSync(localPath, 'utf8');
  const base64Content = Buffer.from(content).toString('base64');
  console.log(`Tamanho do base64: ${base64Content.length} caracteres.`);

  // Limpa o arquivo temporário na VPS primeiro
  console.log('Limpando arquivo temporário na VPS...');
  await runVpsCommand('rm -f /tmp/fitflow_routes.b64');

  // Divide o base64 em blocos de 40.000 caracteres
  const chunkSize = 40000;
  const numChunks = Math.ceil(base64Content.length / chunkSize);
  console.log(`Dividindo em ${numChunks} blocos de no máximo ${chunkSize} caracteres.`);

  for (let i = 0; i < numChunks; i++) {
    const start = i * chunkSize;
    const end = Math.min(start + chunkSize, base64Content.length);
    const chunk = base64Content.substring(start, end);
    
    console.log(`Enviando bloco ${i + 1}/${numChunks} (${chunk.length} chars)...`);
    const appendCmd = `echo -n "${chunk}" >> /tmp/fitflow_routes.b64`;
    const res = await runVpsCommand(appendCmd);
    if (!res) {
      console.error(`Erro ao enviar bloco ${i + 1}`);
      return;
    }
  }

  console.log('Decodificando base64 na VPS...');
  const decodeRes = await runVpsCommand(`base64 -d /tmp/fitflow_routes.b64 > ${remotePath} && rm -f /tmp/fitflow_routes.b64`);
  console.log('Resultado decodificação:', JSON.stringify(decodeRes, null, 2));

  console.log('Verificando tamanho final do arquivo na VPS...');
  const sizeRes = await runVpsCommand(`wc -c ${remotePath}`);
  console.log('Tamanho remoto:', JSON.stringify(sizeRes, null, 2));

  console.log('Reiniciando o PM2 server na VPS...');
  const restartRes = await runVpsCommand('pm2 restart server');
  console.log('Resultado do restart:', JSON.stringify(restartRes, null, 2));
}

main();
