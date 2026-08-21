import fetch from 'node-fetch';

const TOKEN = "eae1fe78ec30d09eb1c483ec9d2820dfcda1badc23711044968b938ac9a526fe";

const res = await fetch('https://api.fgaos.com.br/mcp/exec', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json', 'Authorization': `Bearer ${TOKEN}` },
  body: JSON.stringify({
    tool: 'vps_db_query',
    args: {
      db: 'db_fitflow',
      query: "SELECT column_name, data_type FROM information_schema.columns WHERE table_name='organizations' ORDER BY column_name"
    }
  }),
});
const data = await res.json();
console.log(JSON.stringify(data, null, 2));
