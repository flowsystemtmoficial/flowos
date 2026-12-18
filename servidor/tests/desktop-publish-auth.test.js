import test from 'node:test';
import assert from 'node:assert/strict';
import { tokenMatches, publishTokenConfigured, MIN_PUBLISH_TOKEN_LENGTH } from '../src/desktop/publish_auth.js';

const STRONG = 'a'.repeat(MIN_PUBLISH_TOKEN_LENGTH) + 'b1';

test('aceita só o token exato', () => {
  assert.equal(tokenMatches(STRONG, STRONG), true);
  assert.equal(tokenMatches(STRONG + 'x', STRONG), false);
  assert.equal(tokenMatches('b'.repeat(STRONG.length), STRONG), false);
});

test('sem token configurado o caminho fica desligado', () => {
  for (const expected of [undefined, null, '', 'curto', 123]) {
    assert.equal(tokenMatches('curto', expected), false);
    assert.equal(tokenMatches('', expected), false);
    assert.equal(publishTokenConfigured(expected), false);
  }
});

test('token configurado fraco (curto) é recusado mesmo se igual', () => {
  const weak = 'x'.repeat(MIN_PUBLISH_TOKEN_LENGTH - 1);
  assert.equal(tokenMatches(weak, weak), false);
  assert.equal(publishTokenConfigured(weak), false);
});

test('valor recebido ausente ou de outro tipo é recusado', () => {
  for (const provided of [undefined, null, '', 42, ['x'], {}]) {
    assert.equal(tokenMatches(provided, STRONG), false);
  }
  assert.equal(publishTokenConfigured(STRONG), true);
});
