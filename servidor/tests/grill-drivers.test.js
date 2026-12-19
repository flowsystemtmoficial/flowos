import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeDriverName } from '../src/grill/delivery_rules.js';

test('nome do entregador: colapsa espaços e faz trim', () => {
  assert.equal(normalizeDriverName('  Bruno   Silva '), 'Bruno Silva');
});

test('nome do entregador: vazio ou não-texto é recusado', () => {
  assert.throws(() => normalizeDriverName('   '), /nome do entregador/);
  assert.throws(() => normalizeDriverName(undefined), /nome do entregador/);
  assert.throws(() => normalizeDriverName(42), /nome do entregador/);
});

test('nome do entregador: acima de 60 caracteres é recusado', () => {
  assert.equal(normalizeDriverName('a'.repeat(60)).length, 60);
  assert.throws(() => normalizeDriverName('a'.repeat(61)), /até 60/);
});
