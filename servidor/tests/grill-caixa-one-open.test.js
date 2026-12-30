import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { CAIXA_JA_ABERTO_MSG, OPEN_CAIXA_INDEX, translateOpenCaixaError } from '../src/grill/caixa_opening.js';

const read = (path) => readFileSync(new URL(path, import.meta.url), 'utf8');

test('o índice é por loja e operador, criado antes de remover o antigo', () => {
  const src = read('../src/routes/grill_sync_routes.js');
  const create = src.search(/CREATE UNIQUE INDEX IF NOT EXISTS \$\{OPEN_CAIXA_INDEX\}\s+ON grill_caixas \(organization_slug, lower\(opened_by\)\) WHERE status = 'aberto'/);
  const drop = src.indexOf("DROP INDEX IF EXISTS idx_grill_caixa_one_open'");
  assert.ok(create > 0, 'índice novo');
  assert.ok(drop > create, 'DROP do antigo depois do CREATE');
  assert.doesNotMatch(src, /CREATE UNIQUE INDEX IF NOT EXISTS idx_grill_caixa_one_open\b/);
});

test('violação do índice vira mensagem para o operador', () => {
  const raw = Object.assign(new Error('duplicate key value violates unique constraint'), {
    code: '23505',
    constraint: OPEN_CAIXA_INDEX,
  });
  assert.equal(translateOpenCaixaError(raw).message, CAIXA_JA_ABERTO_MSG);
});

test('outros erros passam como vieram', () => {
  const other = Object.assign(new Error('pkey'), { code: '23505', constraint: 'grill_caixas_pkey' });
  assert.equal(translateOpenCaixaError(other), other);
});

test('abrirCaixa traduz o erro do INSERT', () => {
  assert.match(read('../src/routes/grill_routes.js'), /throw translateOpenCaixaError\(err\)/);
});
