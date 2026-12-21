import test from 'node:test';
import assert from 'node:assert/strict';
import { resolveAutoflowAgency, linkAutoflowUser } from '../src/lib/autoflow_user_link.js';

// Pool falso: registra as consultas e responde conforme o primeiro trecho que casar.
function fakePool(answers = {}) {
  const calls = [];
  return {
    calls,
    async query(sql, params) {
      calls.push({ sql, params });
      const key = Object.keys(answers).find((k) => sql.includes(k));
      const answer = key ? answers[key] : [];
      if (answer instanceof Error) throw answer;
      return { rows: answer };
    },
  };
}

const platformAdmin = { role: 'alinhamento_admin', email: 'admin@exemplo.com' };
const agency = { id: 'ag-1', slug: 'loja', name: 'Loja' };
const authUser = { id: 7, username: 'joao', email: 'joao@exemplo.com' };

test('exige uma revenda', async () => {
  await assert.rejects(
    resolveAutoflowAgency({ autoPool: fakePool(), creator: platformAdmin }),
    { status: 400 },
  );
});

test('revenda nova só é aceita com endereço válido e livre', async () => {
  const pending = await resolveAutoflowAgency({
    autoPool: fakePool(), creator: platformAdmin, organizationSlug: 'Minha-Loja', agencyName: 'Minha Loja',
  });
  assert.deepEqual(pending, { id: null, slug: 'minha-loja', name: 'Minha Loja' });

  for (const organizationSlug of ['autoflow', 'com espaço', '-loja']) {
    await assert.rejects(
      resolveAutoflowAgency({ autoPool: fakePool(), creator: platformAdmin, organizationSlug, agencyName: 'X' }),
      { status: 400 },
    );
  }

  await assert.rejects(
    resolveAutoflowAgency({
      autoPool: fakePool({ 'FROM auto_agencies': [agency] }),
      creator: platformAdmin, organizationSlug: 'loja', agencyName: 'Outra',
    }),
    { status: 409 },
  );
});

test('administrador de revenda não escolhe outra revenda', async () => {
  const autoPool = fakePool({ 'FROM auto_users': [agency] });
  const resolved = await resolveAutoflowAgency({
    autoPool,
    creator: { role: 'autoflow_admin', email: 'dono@exemplo.com' },
    organizationSlug: 'concorrente',
    agencyName: 'Concorrente',
  });
  assert.equal(resolved.slug, 'loja');
  assert.deepEqual(autoPool.calls[0].params, ['dono@exemplo.com']);
});

test('grava o usuário na revenda com o papel certo', async () => {
  const autoPool = fakePool();
  const pool = fakePool();
  await linkAutoflowUser({ pool, autoPool, authUser, role: 'autoflow_admin', agency });
  assert.deepEqual(autoPool.calls[0].params, ['7', 'joao', 'joao@exemplo.com', 'admin', 'ag-1']);
  assert.deepEqual(pool.calls[0].params, [7, 'autoflow_admin', 'loja']);
});

test('falha no vínculo apaga a revenda recém-criada', async () => {
  const autoPool = fakePool({ 'INSERT INTO auto_agencies': [{ id: 'nova' }] });
  const pool = fakePool({ user_app_access: new Error('falhou') });
  await assert.rejects(
    linkAutoflowUser({ pool, autoPool, authUser, role: 'autoflow_admin', agency: { id: null, slug: 'nova', name: 'Nova' } }),
    /falhou/,
  );
  assert.ok(autoPool.calls.some((c) => c.sql.startsWith('DELETE FROM auto_agencies')));
});
