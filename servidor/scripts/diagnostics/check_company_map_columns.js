import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(__dirname, '../../.env') });
import fetch from 'node-fetch';

const MCP_SECRET_TOKEN = process.env.MCP_SECRET_TOKEN;

async function main() {
  const checkCmd = `node -e '
    (async () => {
      const { alinhamentoPool } = await import("/root/servidor_tcp/src/db_alinhamento.js");
      const res = await alinhamentoPool.query("SELECT column_name FROM information_schema.columns WHERE table_name = \\$1", ["aln_business_company_maps"]);
      console.log("Columns:", res.rows.map(r => r.column_name));
      process.exit(0);
    })().catch(e => { console.error(e); process.exit(1); });
  '`;

  const response = await fetch('https://api.fgaos.com.br/mcp/exec', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${MCP_SECRET_TOKEN}`
    },
    body: JSON.stringify({
      tool: 'vps_run_command',
      arguments: { command: checkCmd, confirm: true }
    })
  });

  const data = await response.json();
  console.log('VPS Response:', JSON.stringify(data, null, 2));
}

main();
