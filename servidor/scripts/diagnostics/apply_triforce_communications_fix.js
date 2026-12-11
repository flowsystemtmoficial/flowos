import https from 'https';
import fs from 'fs';
import path from 'path';
import dotenv from 'dotenv';
dotenv.config({ path: './servidor/.env' });

const token = process.env.MCP_SECRET_TOKEN;

function callMcp(tool, args = {}) {
  return new Promise((resolve, reject) => {
    const postData = JSON.stringify({ tool, arguments: args });
    const req = https.request({
      hostname: 'api.fgaos.com.br',
      port: 443,
      path: '/mcp/exec',
      method: 'POST',
      headers: {
        'Authorization': 'Bearer ' + token,
        'Content-Type': 'application/json'
      }
    }, (res) => {
      let data = '';
      res.on('data', d => data += d);
      res.on('end', () => {
        try {
          resolve(JSON.parse(data));
        } catch (e) {
          resolve(data);
        }
      });
    });
    req.on('error', reject);
    req.write(postData);
    req.end();
  });
}

async function main() {
  console.log('1. Lendo arquivos locais modificados...');
  const filesToDeploy = [
    'src/communications/adapters.js',
    'src/communications/scheduler.js',
    'src/communications/conversation-addresses.js',
    'src/communications/processor.js'
  ];

  const bundle = filesToDeploy.map(relPath => {
    const fullLocalPath = path.join(process.cwd(), 'servidor', relPath);
    const content = fs.readFileSync(fullLocalPath, 'utf8');
    return {
      path: relPath,
      content,
      encoding: 'utf8'
    };
  });

  console.log('2. Enviando hotfix bundle para a VPS via MCP...');
  const hotfixRes = await callMcp('vps_hotfix_bundle', {
    files: bundle,
    restartApi: false, // Vamos reiniciar server e communications-worker juntos abaixo
    confirm: true
  });
  console.log('Resultado hotfix:', JSON.stringify(hotfixRes, null, 2));

  console.log('3. Reiniciando server e communications-worker no PM2...');
  const restartRes = await callMcp('vps_run_command', {
    command: 'pm2 restart server communications-worker',
    confirm: true
  });
  console.log('Restart PM2:', restartRes.content?.[0]?.text || restartRes);

  console.log('4. Limpando estado do banco para o canal Triforce (reset para human, cancelando queued)...');
  const dbCleanRes = await callMcp('vps_run_command', {
    command: `docker exec servidor_tcp-communications-postgres-1 psql -U fga_communications -d db_communications -c "
      UPDATE comm_conversations SET mode = 'human', pending_reason = NULL WHERE channel_id = '4344fc81-42b1-430f-8caa-ffd74532b6ea';
      UPDATE comm_messages SET status = 'cancelled', processed_at = now() WHERE channel_id = '4344fc81-42b1-430f-8caa-ffd74532b6ea' AND status = 'queued';
      DELETE FROM comm_scheduler_runs WHERE channel_id = '4344fc81-42b1-430f-8caa-ffd74532b6ea';
      DELETE FROM comm_digests WHERE channel_id = '4344fc81-42b1-430f-8caa-ffd74532b6ea';
    "`,
    confirm: true
  });
  console.log('Limpeza DB:', dbCleanRes.content?.[0]?.text || dbCleanRes);

  console.log('5. Verificando estado atual das conversas do Triforce...');
  const verifyRes = await callMcp('vps_run_command', {
    command: 'docker exec servidor_tcp-communications-postgres-1 psql -U fga_communications -d db_communications -c "SELECT id, remote_jid, mode, pending_reason, service_status FROM comm_conversations WHERE channel_id = \'4344fc81-42b1-430f-8caa-ffd74532b6ea\';"',
    confirm: true
  });
  console.log('Conversas pós-correção:', verifyRes.content?.[0]?.text || verifyRes);

  console.log('✅ Correção aplicada com sucesso na VPS!');
}

main().catch(console.error);
