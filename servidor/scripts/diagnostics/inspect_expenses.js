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
  return response.json();
}

async function run() {
  console.log('--- EXPENSES ---');
  const exp = await runVpsCommand('docker exec flowos-postgres psql -U flowos_user -d postgres -c "SELECT id, descricao, categoria, recorrencia, valor_mensal, parcelado, data_vencimento, proximo_vencimento FROM fin_expenses;"');
  console.log(exp?.result?.stdout || exp?.result || exp);

  console.log('--- PAYMENTS ---');
  const pay = await runVpsCommand('docker exec flowos-postgres psql -U flowos_user -d postgres -c "SELECT id, expense_id, valor, pago_em, competencia FROM fin_expense_payments;"');
  console.log(pay?.result?.stdout || pay?.result || pay);
}

run();
