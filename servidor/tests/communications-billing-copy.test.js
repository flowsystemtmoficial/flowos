import test from 'node:test';
import assert from 'node:assert/strict';
import { billingReminderCopy,monthlyReference } from '../src/communications/fitflow-billing-copy.js';

test('cobrança usa referência financeira, incluindo ano, e distingue atraso de pendência',()=>{
  const pending={expected_amount:8000,reference_month:'2026-10-01',days_until:5,status:'pending'};
  assert.match(billingReminderCopy('CT',pending),/outubro\/2026/);
  assert.match(billingReminderCopy('CT',pending),/em aberto/);
  assert.doesNotMatch(billingReminderCopy('CT',pending),/atrasada/);
  const late={...pending,reference_month:'2025-12-01',days_until:-20};
  assert.match(billingReminderCopy('CT',late),/dezembro\/2025/);
  assert.match(billingReminderCopy('CT',late),/atrasada/);
  assert.equal(monthlyReference(new Date('2026-03-01T00:00:00Z')),'março/2026');
  assert.equal(monthlyReference('2026-13-01'),null);
  assert.match(billingReminderCopy('CT',{...late,reference_month:null}),/mês de referência não informado/);
});
