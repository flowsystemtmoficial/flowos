import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeGrillSlug, buildGrillManifest } from '../src/grill/web_slug.js';

test('slug válido é normalizado', () => {
  assert.equal(normalizeGrillSlug(' Bragas '), 'bragas');
  assert.equal(normalizeGrillSlug('espetinhos-bragas'), 'espetinhos-bragas');
});

test('slug reservado ou inválido é recusado', () => {
  for (const s of ['api', 'www', 'triforce', 'x', '-ab', 'ab-', 'a b', 'ação', '', 'a'.repeat(50)]) {
    assert.throws(() => normalizeGrillSlug(s), s);
  }
});

test('manifest usa nome, cor e logo do restaurante', () => {
  const m = buildGrillManifest('https://bragas.fgaos.com.br', {
    name: 'Bragas', app_name: 'Espetinhos Bragas', primary_color: 'FF4500', logo_url: 'https://api.fgaos.com.br/uploads/l.png',
  });
  assert.equal(m.name, 'Espetinhos Bragas');
  assert.equal(m.theme_color, '#FF4500');
  assert.equal(m.icons[0].type, 'image/png');
  assert.equal(m.start_url, '/');
});

test('manifest sem organização cai no genérico', () => {
  const m = buildGrillManifest('https://x.fgaos.com.br', null);
  assert.equal(m.name, 'GrillFlow');
  assert.ok(m.icons[0].src.endsWith('/icons/Icon-192.png'));
});

import { loginOrgMismatch } from '../src/auth.js';

test('login por subdomínio: só a própria organização (ou admin da plataforma) entra', () => {
  const u = { role: 'grill_admin', organization_slug: 'bragas' };
  assert.equal(loginOrgMismatch(u, 'grillflow', 'bragas'), false);
  assert.equal(loginOrgMismatch(u, 'grillflow', 'Bragas'), false);
  assert.equal(loginOrgMismatch(u, 'grillflow', 'outra'), true);
  assert.equal(loginOrgMismatch({ role: 'grill_caixa', organization_slug: null }, 'grillflow', 'bragas'), true);
  assert.equal(loginOrgMismatch({ role: 'flowos_admin', organization_slug: null }, 'grillflow', 'bragas'), false);
  assert.equal(loginOrgMismatch(u, 'grillflow', ''), false);
  assert.equal(loginOrgMismatch(u, 'fitflow', 'outra'), false);
});
