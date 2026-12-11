import { readFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import vm from 'node:vm';
import { randomUUID } from 'node:crypto';

const source = (await readFile(new URL('../../src/routes/alinhamento_capsulas_routes.js', import.meta.url), 'utf8'))
  .replace(/^import .*;\r?\n/gm, '').replace(/export /g, '');
const calls = [];
let result = [];
const context = vm.createContext({ URL, Date, randomUUID,
  todayStr: () => '2026-10-08', requireOwner: async () => 'owner@example.com',
  httpError: (message) => new Error(message),
  alinhamentoPool: { query: async (sql, params) => { calls.push({ sql, params }); return { rows: result }; } },
});
vm.runInContext(`${source}\nglobalThis.api = { validarCapsula, alinhamentoCapsulasQueries, alinhamentoCapsulasMutations, lembretesCapsulas };`, context);
const { api } = context;
const valid = { titulo: 'Para o futuro', mensagem: 'Olá', abertura: '2028-10-08' };

test('valida conteúdo, data futura real e links seguros', () => {
  assert.equal(api.validarCapsula(valid, '2026-10-08').titulo, valid.titulo);
  assert.equal(api.validarCapsula({ ...valid, mensagem: '', videoUrl: 'https://example.com/video' }, '2026-10-08').video, 'https://example.com/video');
  for (const patch of [{ titulo: '' }, { mensagem: '' }, { abertura: '2026-10-08' }, { abertura: '2028-02-30' }, { videoUrl: 'javascript:alert(1)' }, { videoUrl: 'https://user:password@example.com' }]) {
    assert.throws(() => api.validarCapsula({ ...valid, ...patch }, '2026-10-08'));
  }
});
test('lista somente metadados e restringe ao proprietário', async () => {
  await api.alinhamentoCapsulasQueries['alinhamento:listCapsulas']({});
  const call = calls.at(-1);
  assert.equal(call.params[0], 'owner@example.com');
  assert.match(call.sql, /WHERE owner_email = \$1/);
  assert.doesNotMatch(call.sql, /SELECT[^]*mensagem/);
  assert.match(call.sql, /video_url IS NOT NULL/);
});
test('abertura exige proprietário e data liberada, preservando primeira abertura', async () => {
  result = [];
  await assert.rejects(api.alinhamentoCapsulasMutations['alinhamento:openCapsula']({}, { id: randomUUID() }), /indisponível/);
  const call = calls.at(-1);
  assert.match(call.sql, /owner_email = \$2 AND abertura <= \$3::date/);
  assert.match(call.sql, /COALESCE\(aberta_em, NOW\(\)\)/);
  assert.equal(call.params[1], 'owner@example.com');
});
test('lembrete não inclui conteúdo privado', async () => {
  result = [{ id: 'capsula-1' }];
  const reminders = await api.lembretesCapsulas('owner@example.com');
  assert.equal(reminders[0].rota, '/alinhamento/capsulas');
  assert.match(calls.at(-1).sql, /aberta_em IS NULL/);
  assert.equal(reminders[0].mensagem, undefined);
});
