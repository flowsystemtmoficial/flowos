import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import http from 'node:http';
import readline from 'node:readline';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

import { selectClientToken } from '../src/mcp_security.js';

const tokens = { mutate: 'escrita-teste', read: 'leitura-teste' };

test('ferramentas de leitura usam o token de leitura; as demais, o de escrita', () => {
  assert.equal(selectClientToken('vps_get_logs', tokens), tokens.read);
  assert.equal(selectClientToken('vps_db_exec', tokens), tokens.mutate);
  assert.equal(selectClientToken('ferramenta_desconhecida', tokens), tokens.mutate);
});

test('sem token de leitura, mantém o comportamento anterior', () => {
  assert.equal(selectClientToken('vps_get_logs', { mutate: tokens.mutate, read: '' }), tokens.mutate);
});

test('a ponte envia à VPS o token correspondente a cada ferramenta', { timeout: 20_000 }, async (t) => {
  const seen = {};
  const server = http.createServer((req, res) => {
    let body = '';
    req.on('data', (chunk) => { body += chunk; });
    req.on('end', () => {
      if (req.url === '/mcp/exec') seen[JSON.parse(body).tool] = req.headers.authorization;
      res.setHeader('Content-Type', 'application/json');
      res.end(JSON.stringify(req.url === '/mcp/tools' ? { tools: [] } : { content: [] }));
    });
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => server.close());

  const bridge = spawn(process.execPath, [
    fileURLToPath(new URL('../scripts/admin/mcp-bridge.js', import.meta.url)),
    `http://127.0.0.1:${server.address().port}/mcp`,
  ], {
    env: { ...process.env, MCP_SECRET_TOKEN: tokens.mutate, MCP_READONLY_TOKEN: tokens.read },
    stdio: ['pipe', 'pipe', 'inherit'],
  });
  t.after(() => bridge.kill());

  const lines = readline.createInterface({ input: bridge.stdout })[Symbol.asyncIterator]();
  for (const [id, name] of [[1, 'vps_health'], [2, 'vps_db_exec']]) {
    bridge.stdin.write(`${JSON.stringify({ jsonrpc: '2.0', id, method: 'tools/call', params: { name } })}\n`);
    const { value } = await lines.next();
    assert.equal(JSON.parse(value).id, id);
  }
  assert.deepEqual(seen, {
    vps_health: `Bearer ${tokens.read}`,
    vps_db_exec: `Bearer ${tokens.mutate}`,
  });
});
