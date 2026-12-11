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
  console.log('--- Aplicando patch de requireFlowosAdmin na VPS ---');

  const pyScript = `
import re

files_to_patch = [
    ('/root/servidor_tcp/src/fitflow_fga_billing_helpers.js',
     r"payload\\.role !== 'flowos_admin'",
     "payload.role !== 'flowos_admin' && payload.role !== 'alinhamento_admin'"),
    ('/root/servidor_tcp/src/routes/fitflow_app_clients.js',
     r"payload\\.role !== 'flowos_admin'",
     "(payload.role !== 'flowos_admin' && payload.role !== 'alinhamento_admin')"),
    ('/root/servidor_tcp/src/routes/fitflow_error_logs.js',
     r"payload\\.role !== 'flowos_admin'",
     "(payload.role !== 'flowos_admin' && payload.role !== 'alinhamento_admin')"),
]

for file_path, pattern, repl in files_to_patch:
    try:
        with open(file_path, 'r', encoding='utf-8') as f:
            content = f.read()
        if re.search(pattern, content):
            new_content = re.sub(pattern, repl, content)
            with open(file_path, 'w', encoding='utf-8') as f:
                f.write(new_content)
            print(f"Patched: {file_path}")
        else:
            print(f"Pattern not found or already patched: {file_path}")
    except Exception as e:
        print(f"Error {file_path}: {e}")
`;

  const b64 = Buffer.from(pyScript).toString('base64');
  const cmd = `python3 -c "import base64; exec(base64.b64decode('${b64}').decode('utf-8'))"`;
  const res = await runVpsCommand(cmd);
  console.log('Resultado do patch:', res);

  console.log('--- Reiniciando pm2 server ---');
  const pm2Res = await runVpsCommand('pm2 restart server');
  console.log('Resultado pm2 restart:', pm2Res);
}

main();
