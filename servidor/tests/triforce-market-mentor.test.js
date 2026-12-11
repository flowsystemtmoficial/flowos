import test from 'node:test';
import assert from 'node:assert/strict';
import {selectMarketContext} from '../src/mentor/market-context.js';
import {mentorPrompt} from '../src/mentor/provider.js';
const id='11111111-1111-4111-8111-111111111111';
test('mercado explícito usa conta autenticada e limita contexto sem expor credenciais',async()=>{
 let parameters;
 const db={query:async(sql,args)=>{assert.match(sql,/owner_email=\$2/);parameters=args;return {rows:[{id,name:'Academias',details:{pains:'a'.repeat(2000),notes:'b'.repeat(2000),audience:'c'.repeat(2000),evidence:'d'.repeat(2000),password:'segredo'}}]};}};
 const [result]=await selectMarketContext(db,'owner@test.local',`MERCADO_ID:${id}`);
 assert.deepEqual(parameters,[id,'owner@test.local']);
 assert.ok(JSON.stringify(result.data).length<=6000);
 assert.ok(!JSON.stringify(result).includes('segredo'));
 assert.equal(result.data.contexto_parcial,true);
});
test('mercado de outra conta não é incluído e texto comum não dispara consulta',async()=>{
 let calls=0;const db={query:async()=>{calls++;return {rows:[]};}};
 assert.deepEqual(await selectMarketContext(db,'other@test.local',`MERCADO_ID:${id}`),[]);
 assert.deepEqual(await selectMarketContext(db,'other@test.local','Analise academias'),[]);
 assert.equal(calls,1);
});
test('análise exige distinguir hipóteses, contexto cadastrado e ausência de pesquisa externa',()=>{
 assert.match(mentorPrompt,/Você não pesquisa a internet/);
 assert.match(mentorPrompt,/um único CT não representam todo o mercado/);
 assert.match(mentorPrompt,/Uma sugestão de ficha não está salva/);
 assert.match(mentorPrompt,/até três perguntas/);
});
