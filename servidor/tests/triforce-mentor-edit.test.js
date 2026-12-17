import test from 'node:test';
import assert from 'node:assert/strict';
import { createMentorStorage } from '../src/mentor/storage.js';

const fakeDb = (pending = 0) => {
  const calls = [];
  return {
    calls,
    query: async (sql, params) => {
      calls.push({ sql, params });
      if (sql.includes('tri_mentor_requests')) return { rowCount: pending, rows: [] };
      return { rowCount: params[1].length, rows: [] };
    },
  };
};

test('removeMessages apaga só os ids do dono informado', async () => {
  const db = fakeDb();
  const res = await createMentorStorage(db).removeMessages('a@b.c', { ids: [10, '11', 10] });
  assert.deepEqual(res, { success: true, deleted: 2 });
  const del = db.calls.at(-1);
  assert.match(del.sql, /owner_email=\$1/);
  assert.deepEqual(del.params, ['a@b.c', ['10', '11']]);
});

test('removeMessages recusa ids inválidos, lista vazia e resposta em andamento', async () => {
  const s = createMentorStorage(fakeDb());
  await assert.rejects(s.removeMessages('a@b.c', { ids: [] }));
  await assert.rejects(s.removeMessages('a@b.c', { ids: ['1; DROP TABLE x'] }));
  await assert.rejects(createMentorStorage(fakeDb(1)).removeMessages('a@b.c', { ids: [1] }), /em andamento/);
});
