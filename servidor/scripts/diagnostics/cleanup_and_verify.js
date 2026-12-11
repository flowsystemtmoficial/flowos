import https from 'https';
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
        try { resolve(JSON.parse(data)); } catch (e) { resolve(data); }
      });
    });
    req.on('error', reject);
    req.write(postData);
    req.end();
  });
}

async function main() {
  console.log('Worker out log:');
  const out = await callMcp('vps_run_command', {
    command: 'tail -n 20 /root/.pm2/logs/communications-worker-out-2.log',
    confirm: true
  });
  console.log(out.content?.[0]?.text || out);
}

main().catch(console.error);
