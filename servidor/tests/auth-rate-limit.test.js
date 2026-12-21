import test from 'node:test';
import assert from 'node:assert/strict';
import express from 'express';
import { authRateLimit } from '../src/auth_rate_limit.js';

async function withApp(options, run) {
  const app = express();
  app.use('/auth', authRateLimit({ secret: 'segredo-de-teste', ...options }));
  app.post('/auth/login', (req, res) => res.json({ login: req.body.login }));
  const server = app.listen(0);
  const url = `http://127.0.0.1:${server.address().port}/auth/login`;
  const login = async name => {
    const res = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ login: name }),
    });
    await res.arrayBuffer();
    return res.status;
  };
  try {
    await run(login);
  } finally {
    server.close();
  }
}

test('contas diferentes no mesmo IP não dividem o limite', () =>
  withApp({ perAccount: 2, perIp: 100 }, async login => {
    assert.equal(await login('ana'), 200);
    assert.equal(await login(' ANA '), 200);
    assert.equal(await login('ana'), 429);
    assert.equal(await login('bia'), 200);
  }));

test('o teto por IP segura quem tenta várias contas', () =>
  withApp({ perAccount: 2, perIp: 3 }, async login => {
    for (const name of ['a', 'b', 'c']) assert.equal(await login(name), 200);
    assert.equal(await login('d'), 429);
  }));
