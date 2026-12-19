import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// Em banco novo o ALTER antes do CREATE quebrava o schema (relation "grill_delivery_drivers" does not exist).
test('grill_delivery_drivers é criada antes dos ALTER que a alteram', () => {
  const src = readFileSync(new URL('../src/routes/grill_pdv_schema.js', import.meta.url), 'utf8');
  const create = src.indexOf('CREATE TABLE IF NOT EXISTS grill_delivery_drivers');
  assert.ok(create > 0);
  for (const m of src.matchAll(/ALTER TABLE grill_delivery_drivers/g)) {
    assert.ok(m.index > create, 'ALTER antes do CREATE');
  }
});
