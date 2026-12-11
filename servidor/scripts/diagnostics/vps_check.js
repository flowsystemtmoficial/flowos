import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(__dirname, '../../.env') });
import fetch from 'node-fetch';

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
          command: command,
          confirm: true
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
  console.log('--- auth_users por app e role ---');
  const res1 = await runVpsCommand(`docker exec flowos-postgres psql -U flowos_user -d db_guardian -c "SELECT count(*), app, role FROM auth_users GROUP BY app, role;"`);
  console.log(res1?.content?.[0]?.text);

  console.log('--- db_fitflow members count ---');
  const res2 = await runVpsCommand(`docker exec flowos-postgres psql -U flowos_user -d db_fitflow -c "SELECT count(*) FROM members;"`);
  console.log(res2?.content?.[0]?.text);

  console.log('--- db_fitflow users count ---');
  const res3 = await runVpsCommand(`docker exec flowos-postgres psql -U flowos_user -d db_fitflow -c "SELECT count(*), role FROM users GROUP BY role;"`);
  console.log(res3?.content?.[0]?.text);
}

main();
