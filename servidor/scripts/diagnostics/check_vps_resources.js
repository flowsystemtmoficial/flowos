import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const envPath = path.join(__dirname, '../../.env');
const envContent = fs.readFileSync(envPath, 'utf8');
const env = {};
for (const line of envContent.split('\n')) {
  const match = line.match(/^\s*([\w.-]+)\s*=\s*(.*)?\s*$/);
  if (match) {
    let value = match[2] || '';
    if (value.startsWith('"') && value.endsWith('"')) value = value.slice(1, -1);
    else if (value.startsWith("'") && value.endsWith("'")) value = value.slice(1, -1);
    env[match[1]] = value.trim();
  }
}

const MCP_SECRET_TOKEN = env.MCP_SECRET_TOKEN;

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
        arguments: { command }
      })
    });

    if (!response.ok) {
      const errText = await response.text();
      return `HTTP ${response.status}: ${errText}`;
    }

    const data = await response.json();
    if (data.stdout) return data.stdout;
    if (data.result?.stdout) return data.result.stdout;
    return JSON.stringify(data, null, 2);
  } catch (error) {
    return `Erro: ${error.message}`;
  }
}

async function main() {
  console.log('=== 1. MEMÓRIA RAM & SWAP ===');
  console.log(await runVpsCommand('free -h'));

  console.log('\n=== 2. CPU & UPTIME ===');
  console.log(await runVpsCommand('uptime && lscpu | grep -E "Model name|CPU\\(s\\):"'));

  console.log('\n=== 3. DISCO ===');
  console.log(await runVpsCommand('df -h /'));

  console.log('\n=== 4. PROCESSOS PM2 ===');
  console.log(await runVpsCommand('pm2 status'));

  console.log('\n=== 5. CONTAINERS DOCKER ===');
  console.log(await runVpsCommand('docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'));

  console.log('\n=== 6. CONSUMO DE MEMÓRIA POR PROCESSO (TOP 10) ===');
  console.log(await runVpsCommand('ps aux --sort=-%mem | head -n 11'));

  console.log('\n=== 7. DOCKER STATS (RAM CONSUMIDA POR CONTAINER) ===');
  console.log(await runVpsCommand('docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}"'));
}

main();
