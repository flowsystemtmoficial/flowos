import test from 'node:test';
import assert from 'node:assert/strict';
import { fetchInfraSite, htmlToText, clearInfraSiteCache, SITE_LIMITS } from '../src/mentor/infra-site-content.js';

const page = body => `<html><head><title>Site &amp; Cia</title><script>var x=1</script></head><body><nav>Menu</nav>${body}</body></html>`;
const okFetch = (map, calls = []) => async url => {
  calls.push(url);
  const path = new URL(url).pathname.replace(/^\/(growth-restaurante|imobgrowth)/, '') || '/';
  return map[path] ? { ok: true, text: async () => map[path] } : { ok: false, text: async () => '' };
};

test('htmlToText mantém títulos e listas e descarta script', () => {
  const { title, text } = htmlToText(page('<h1>Olá</h1><p>Texto &quot;bom&quot;</p><ul><li>A</li><li>B</li></ul>'));
  assert.equal(title, 'Site & Cia');
  assert.match(text, /# Olá/);
  assert.match(text, /- A\n- B/);
  assert.match(text, /Texto "bom"/);
  assert.doesNotMatch(text, /var x/);
});

test('busca as páginas da infra, deduplica menu repetido e usa cache', async () => {
  clearInfraSiteCache();
  const calls = [];
  const fetch = okFetch({ '/': page('<h1>Home</h1><p>Planos a partir de R$ 70</p>'), '/planos': page('<h1>Planos</h1>') }, calls);
  const site = await fetchInfraSite('growth-restaurante', { fetch, now: () => 1000 });
  assert.deepEqual(site.paginas.map(p => p.rota), ['/', '/planos']);
  assert.match(site.paginas[0].texto, /R\$ 70/);
  assert.doesNotMatch(site.paginas[1].texto, /Menu/); // já visto na home
  const n = calls.length;
  await fetchInfraSite('growth-restaurante', { fetch, now: () => 1000 + SITE_LIMITS.ttlMs - 1 });
  assert.equal(calls.length, n);
});

test('falha de rede devolve null, ou o último valor bom (stale-on-error)', async () => {
  clearInfraSiteCache();
  const down = async () => { throw new Error('offline'); };
  assert.equal(await fetchInfraSite('imobgrowth', { fetch: down, now: () => 0 }), null);
  const good = await fetchInfraSite('imobgrowth', { fetch: okFetch({ '/': page('<h1>Imob</h1>') }), now: () => 0 });
  const stale = await fetchInfraSite('imobgrowth', { fetch: down, now: () => SITE_LIMITS.ttlMs + 1 });
  assert.deepEqual(stale, good);
});

test('infra desconhecida não busca nada e respeita limite por página', async () => {
  clearInfraSiteCache();
  assert.equal(await fetchInfraSite('outra', { fetch: async () => { throw new Error('não deveria'); } }), null);
  const big = page(`<p>${'x'.repeat(SITE_LIMITS.perPage * 2)}</p>`);
  const site = await fetchInfraSite('imobgrowth', { fetch: okFetch({ '/': big }), now: () => 0 });
  assert.equal(site.paginas[0].texto.length, SITE_LIMITS.perPage);
});
