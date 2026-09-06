import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(__dirname, '../../.env') });
import fetch from 'node-fetch';
import fs from 'fs';
import path from 'path';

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
  console.log(`Tamanho do arquivo: ${content.length} caracteres. Base64: ${base64Content.length} caracteres.`);

  // Vamos salvar o base64 em um arquivo temporário na VPS e decodificar para evitar limites de linha
  console.log('Enviando arquivo base64 para a VPS...');
  
  // Escreve o base64 para um arquivo temporário na VPS
  // Usamos python ou um comando simples para ler stdin se o comando for muito grande, ou podemos enviar em blocos se necessário.
  // Vamos primeiro tentar enviar o comando base64 diretamente usando echo -n
  // Se for muito grande, podemos fazer de forma segura.
  const writeCommand = `echo -n "${base64Content}" > /tmp/fitflow_routes.b64 && base64 -d /tmp/fitflow_routes.b64 > ${remotePath} && rm /tmp/fitflow_routes.b64`;
  
  console.log('Executando comando de escrita na VPS...');
  const res = await runVpsCommand(writeCommand);
  console.log('Resultado da escrita:', JSON.stringify(res, null, 2));

  // Vamos verificar o tamanho do arquivo remoto para ter certeza
  console.log('Verificando tamanho do arquivo na VPS...');
  const sizeRes = await runVpsCommand(`wc -c ${remotePath}`);
  console.log('Tamanho remoto:', JSON.stringify(sizeRes, null, 2));

  // Reinicia o PM2 server na VPS
  console.log('Reiniciando o PM2 server na VPS...');
  const restartRes = await runVpsCommand('pm2 restart server');
  console.log('Resultado do restart:', JSON.stringify(restartRes, null, 2));
}

main();
