import test from 'node:test';
import assert from 'node:assert/strict';
import { isInternalRequest } from '../src/require_localhost.js';

const req = (remoteAddress, headers = {}) => ({ headers, socket: { remoteAddress } });

test('aceita o próprio servidor e os containers Docker', () => {
  for (const ip of ['127.0.0.1', '::1', '::ffff:172.18.0.4', '172.17.0.2', '10.0.0.5']) {
    assert.equal(isInternalRequest(req(ip)), true, ip);
  }
});

test('recusa pedido que passou pelo Nginx, mesmo chegando como 127.0.0.1', () => {
  assert.equal(isInternalRequest(req('127.0.0.1', { 'x-real-ip': '127.0.0.1' })), false);
  assert.equal(isInternalRequest(req('127.0.0.1', { 'x-forwarded-for': '203.0.113.9' })), false);
});

test('recusa IP público, inclusive os começados em 172. fora da faixa privada', () => {
  for (const ip of ['203.0.113.9', '172.104.1.1', '172.15.0.1', '172.32.0.1', '', undefined]) {
    assert.equal(isInternalRequest(req(ip)), false, String(ip));
  }
});
