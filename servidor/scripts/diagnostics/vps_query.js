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

async function diagnose() {
  console.log('--- ADDING MISSING COLUMN TO ORGANIZATIONS ---');
  
  // Alterar tabela
  const alter = await runVpsCommand('docker exec flowos-postgres psql -U flowos_user -d db_fitflow -c "ALTER TABLE organizations ADD COLUMN IF NOT EXISTS business_type VARCHAR(50) DEFAULT \'academia\';"');
  console.log(alter ? alter.result || alter : 'Sem resposta');

  // Verificar novamente as colunas
  const columns = await runVpsCommand('docker exec flowos-postgres psql -U flowos_user -d db_fitflow -c "SELECT column_name, data_type FROM information_schema.columns WHERE table_name = \'organizations\' AND column_name = \'business_type\';"');
  console.log(columns ? columns.result || columns : 'Sem resposta');
}

diagnose();
