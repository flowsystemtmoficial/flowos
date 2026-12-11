import test from 'node:test';
import assert from 'node:assert/strict';
import {date,financeValues,financeSummary,resultValues} from '../src/business/growth-validation.js';
test('resultado rejeita período inválido, números não finitos e fee sem revisão',()=>{
  const base={period:'2026-10-01',metric:'Receita',baseline:0,observed:100,direction:'aumentar',evidence:'Fonte fictícia',status:'registrado'};
  assert.equal(resultValues(base).eligible_result,null);
  for(const patch of [{period:'2026-02-30'},{period:'2026-10-14'},{observed:Infinity},{eligible_result:100},{status:'validado'}])assert.throws(()=>resultValues({...base,...patch}));
  assert.throws(()=>date('2026-13-01'));
});
test('financeiro preserva centavos, isola períodos e não contabiliza cancelados',()=>{
  const entry={occurred_on:'2026-10-14',kind:'entrada',category:'recorrencia',amount:0.1,status:'realizado',description:'Fictício'};
  assert.equal(financeValues(entry).amount,0.1);
  for(const patch of [{amount:1.001},{amount:-1},{category:'trabalho'},{occurred_on:'2026-02-30'}])assert.throws(()=>financeValues({...entry,...patch}));
  assert.deepEqual(financeSummary([entry,{...entry,amount:0.2},{...entry,amount:100,status:'cancelado'},{...entry,occurred_on:'2026-11-01',amount:500,status:'previsto'}]),[
    {period:'2026-11',income:0,expenses:0,planned_income:500,planned_expenses:0,cash_balance:0},
    {period:'2026-10',income:0.3,expenses:0,planned_income:0,planned_expenses:0,cash_balance:0.3},
  ]);
});
