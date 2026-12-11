import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(__dirname, '../../.env') });
import fetch from 'node-fetch';

const TOKEN = process.env.MCP_SECRET_TOKEN;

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
