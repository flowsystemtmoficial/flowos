import test from 'node:test';
import assert from 'node:assert/strict';
import {isExplicitConfirmation,splitHeldActions,CONFIRM_BUTTON_PREFIX,RISKY_ACTION_TYPES} from '../src/mentor/action-guard.js';

test('pergunta que apenas contém "pagar" não confirma ação sensível',()=>{
 assert.equal(isExplicitConfirmation('Quanto devo pagar este mês?'),false);
 assert.equal(isExplicitConfirmation('Preciso pagar a luz, qual o melhor dia'),false);
});

test('negação anula a confirmação',()=>{
 assert.equal(isExplicitConfirmation('não faça isso'),false);
 assert.equal(isExplicitConfirmation('sim, mas não pague agora'),false);
 assert.equal(isExplicitConfirmation('cancela'),false);
});

test('respostas curtas e afirmativas confirmam',()=>{
 for(const q of ['sim','Sim!','confirmo','pode fazer','Pague a conta de luz de 150 reais do Inter'])assert.equal(isExplicitConfirmation(q),true,q);
});

test('texto longo, mesmo começando com "sim", não confirma',()=>{
 const long=`sim ${'palavra '.repeat(25)}`;
 assert.equal(isExplicitConfirmation(long),false);
});

test('botão de confirmação do servidor confirma',()=>{
 assert.equal(isExplicitConfirmation(`${CONFIRM_BUTTON_PREFIX} as ações que você deixou pendentes: pagar_saida.`),true);
});

test('splitHeldActions retém ações de dinheiro sem confirmação e libera as seguras',()=>{
 const actions=[{type:'criar_tarefa',payload:{titulo:'x'}},{type:'pagar_saida',payload:{id:'1'}},{type:'editar_saida',payload:{id:'2'}}];
 const {allowed,held}=splitHeldActions('Quanto devo pagar?',actions);
 assert.deepEqual(allowed.map(a=>a.type),['criar_tarefa']);
 assert.deepEqual(held.map(a=>a.type),['pagar_saida','editar_saida']);
 const confirmed=splitHeldActions('sim',actions);
 assert.equal(confirmed.held.length,0);assert.equal(confirmed.allowed.length,3);
});

test('tipos financeiros novos estão na lista de ações sensíveis',()=>{
 for(const t of ['editar_saida','criar_saida','criar_entrada','criar_investimento','criar_planejamento'])assert.ok(RISKY_ACTION_TYPES.has(t),t);
});
