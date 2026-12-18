import test from 'node:test';
import assert from 'node:assert/strict';
import { tokenMatches, publishTokenConfigured, resolvePublishToken, MIN_PUBLISH_TOKEN_LENGTH } from '../src/desktop/publish_auth.js';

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

test('resolvePublishToken: DESKTOP > APK > MCP, ignora vazios', () => {
  assert.equal(resolvePublishToken({ DESKTOP_UPLOAD_TOKEN: 'd', APK_UPLOAD_TOKEN: 'a', MCP_SECRET_TOKEN: 'm' }), 'd');
  assert.equal(resolvePublishToken({ APK_UPLOAD_TOKEN: 'a', MCP_SECRET_TOKEN: 'm' }), 'a');
  assert.equal(resolvePublishToken({ DESKTOP_UPLOAD_TOKEN: '  ', APK_UPLOAD_TOKEN: '', MCP_SECRET_TOKEN: 'm' }), 'm');
  assert.equal(resolvePublishToken({}), '');
  assert.equal(resolvePublishToken(undefined), resolvePublishToken(process.env));
});

test('token dedicado criado depois passa a valer sozinho e desliga o reaproveitamento', () => {
  const apk = 'a'.repeat(40);
  const dedicated = 'd'.repeat(40);
  assert.equal(tokenMatches(apk, resolvePublishToken({ APK_UPLOAD_TOKEN: apk })), true);
  const env = { APK_UPLOAD_TOKEN: apk, DESKTOP_UPLOAD_TOKEN: dedicated };
  assert.equal(tokenMatches(apk, resolvePublishToken(env)), false);
  assert.equal(tokenMatches(dedicated, resolvePublishToken(env)), true);
});

test('valor recebido ausente ou de outro tipo é recusado', () => {
  for (const provided of [undefined, null, '', 42, ['x'], {}]) {
    assert.equal(tokenMatches(provided, STRONG), false);
  }
  assert.equal(publishTokenConfigured(STRONG), true);
});
