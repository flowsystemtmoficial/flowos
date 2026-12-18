import test from 'node:test';
import assert from 'node:assert/strict';
import {
  githubConfig,
  parseRunTitle,
  runState,
  summarizeRuns,
  validateBuildRequest,
  listBuildRuns,
  dispatchBuild,
  GithubError,
  WORKFLOW_FILE,
} from '../src/desktop/github_builds.js';

const cfg = { token: 'tok', repo: 'o/r', ref: 'main' };

test('githubConfig usa o mesmo token da aba de APK e os padrões', () => {
  assert.deepEqual(githubConfig({ GITHUB_ACTIONS_TOKEN: ' a ' }), { token: 'a', repo: 'flowsystemtmoficial/flowos', ref: 'main' });
  assert.equal(githubConfig({ GITHUB_TOKEN: 'b' }).token, 'b');
  assert.equal(githubConfig({}).token, '');
});

test('parseRunTitle lê o run-name do workflow e ignora o resto', () => {
  assert.deepEqual(parseRunTitle('PDV braga v1.0.6 publicar=true'), { slug: 'braga', version: '1.0.6', publish: true });
  assert.deepEqual(parseRunTitle('PDV x-y_z v10.2.3 publicar=false'), { slug: 'x-y_z', version: '10.2.3', publish: false });
  assert.equal(parseRunTitle('Build GrillFlow Desktop (PDV Windows)'), null);
  assert.equal(parseRunTitle(undefined), null);
});

test('runState', () => {
  assert.equal(runState('queued'), 'na_fila');
  assert.equal(runState('in_progress'), 'rodando');
  assert.equal(runState('completed', 'success'), 'sucesso');
  assert.equal(runState('completed', 'failure'), 'falhou');
  assert.equal(runState('completed', 'cancelled'), 'cancelado');
});

test('summarizeRuns só devolve execuções do painel', () => {
  const runs = summarizeRuns([
    { id: 1, display_title: 'PDV braga v1.0.6 publicar=false', status: 'completed', conclusion: 'success', html_url: 'u1', created_at: 'c1' },
    { id: 2, display_title: 'Build GrillFlow Desktop (PDV Windows)', status: 'completed', conclusion: 'success' },
  ]);
  assert.equal(runs.length, 1);
  assert.deepEqual(runs[0], { id: 1, slug: 'braga', version: '1.0.6', publish: false, state: 'sucesso', url: 'u1', createdAt: 'c1' });
  assert.deepEqual(summarizeRuns(undefined), []);
});

test('validateBuildRequest', () => {
  const ok = { slug: 'braga', version: '1.0.6', publish: true, publishedVersion: '1.0.5' };
  assert.equal(validateBuildRequest(ok), null);
  assert.match(validateBuildRequest({ ...ok, slug: 'Bra ga' }), /Restaurante/);
  assert.match(validateBuildRequest({ ...ok, version: '1.0' }), /Versão inválida/);
  assert.match(validateBuildRequest({ ...ok, version: '1.0.5' }), /não é maior/);
  assert.match(validateBuildRequest({ ...ok, version: '1.0.4' }), /não é maior/);
  // sem publicar, a versão pode repetir (só gera artefatos)
  assert.equal(validateBuildRequest({ ...ok, publish: false, version: '1.0.5' }), null);
  assert.match(validateBuildRequest({ ...ok, runs: [{ slug: 'braga', state: 'rodando' }] }), /em andamento/);
  assert.equal(validateBuildRequest({ ...ok, runs: [{ slug: 'outro', state: 'rodando' }, { slug: 'braga', state: 'sucesso' }] }), null);
});

test('dispatchBuild envia ref e entradas como texto', async () => {
  let call;
  await dispatchBuild(cfg, { slug: 'braga', version: '1.0.6', publish: true }, async (url, init) => {
    call = { url, init };
    return { ok: true, status: 204 };
  });
  assert.match(call.url, new RegExp(`/repos/o/r/actions/workflows/${WORKFLOW_FILE}/dispatches$`));
  assert.equal(call.init.method, 'POST');
  assert.equal(call.init.headers.Authorization, 'Bearer tok');
  assert.deepEqual(JSON.parse(call.init.body), { ref: 'main', inputs: { slug: 'braga', version: '1.0.6', publish: 'true' } });
});

test('dispatchBuild sem token e com erro do GitHub', async () => {
  await assert.rejects(() => dispatchBuild({ ...cfg, token: '' }, {}), (e) => e instanceof GithubError && e.status === 503);
  await assert.rejects(
    () => dispatchBuild(cfg, { slug: 's', version: '1.0.0', publish: false }, async () => ({ ok: false, status: 422, text: async () => 'bad', statusText: '' })),
    /HTTP 422: bad/,
  );
});

test('listBuildRuns', async () => {
  assert.deepEqual(await listBuildRuns({ ...cfg, token: '' }), []);
  const runs = await listBuildRuns(cfg, async (url) => {
    assert.match(url, /event=workflow_dispatch/);
    return { ok: true, json: async () => ({ workflow_runs: [{ id: 9, display_title: 'PDV a v1.0.0 publicar=false', status: 'queued' }] }) };
  });
  assert.equal(runs[0].state, 'na_fila');
  await assert.rejects(() => listBuildRuns(cfg, async () => ({ ok: false, status: 403 })), /HTTP 403/);
});
