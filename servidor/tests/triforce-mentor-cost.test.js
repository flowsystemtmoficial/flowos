import test from 'node:test';
import assert from 'node:assert/strict';
import {priceFor,estimateCostBrl,usdBrlRate,SEARCH_QUERY_USD} from '../src/mentor/cost.js';
import {monthCostBrl,mentorSettings,createMentorBudget} from '../src/mentor/budget.js';
import {createMentorProvider} from '../src/mentor/provider.js';

test('preço: flash-lite não cai no preço do flash e modelo desconhecido não custa zero',()=>{
 assert.equal(priceFor('gemini-2.5-flash-lite').in,0.10);
 assert.equal(priceFor('gemini-2.5-flash').in,0.30);
 assert.equal(priceFor('gemini-2.5-pro').out,10);
 assert.equal(priceFor('gemini-3.5-flash-lite').in,0.10);
 assert.ok(priceFor('modelo-novo').in>0);
});

test('custo estimado em R$ soma tokens e pesquisa com a cotação configurada',()=>{
 const env={TRIFORCE_MENTOR_USD_BRL:'5'};
 assert.equal(usdBrlRate(env),5);assert.equal(usdBrlRate({}),5.5);
 // 1M entrada + 1M saída no flash = US$ 2,80 => R$ 14,00
 assert.equal(estimateCostBrl({model:'gemini-2.5-flash',inputTokens:1e6,outputTokens:1e6},env),14);
 assert.equal(estimateCostBrl({model:'gemini-2.5-flash',searchQueries:2},env),Math.round(2*SEARCH_QUERY_USD*5*10000)/10000);
 assert.equal(estimateCostBrl({model:'x'},env),0);
});

test('custo do mês soma por modelo',async()=>{
 const db={query:async()=>({rows:[{model:'gemini-2.5-flash',input_tokens:'1000000',output_tokens:'0',search_queries:0},{model:'gemini-2.5-pro',input_tokens:'0',output_tokens:'1000000',search_queries:0}]})};
 // flash: US$0,30 + pro: US$10 = US$10,30 * 5 = R$ 51,50
 assert.equal(await monthCostBrl(db,{TRIFORCE_MENTOR_USD_BRL:'5'}),51.5);
});

test('limite mensal em R$ vem do ambiente e fica desligado por padrão',()=>{
 assert.equal(mentorSettings({},'a@b.c').monthlyBudgetBrl,0);
 assert.equal(mentorSettings({TRIFORCE_MENTOR_MONTHLY_BUDGET_BRL:'80'},'a@b.c').monthlyBudgetBrl,80);
 assert.equal(mentorSettings({TRIFORCE_MENTOR_MONTHLY_BUDGET_BRL:'-5'},'a@b.c').monthlyBudgetBrl,0);
});

test('reserva é recusada com 429 quando o gasto estimado atinge o orçamento',async()=>{
 const env={TRIFORCE_MENTOR_ENABLED:'true',TRIFORCE_MENTOR_DATA_APPROVED:'true',GEMINI_API_KEY:'x',TRIFORCE_MENTOR_ALLOWED_OWNERS:'dono@teste.com',TRIFORCE_MENTOR_MONTHLY_BUDGET_BRL:'10',TRIFORCE_MENTOR_USD_BRL:'5'};
 const calls=[];
 const client={release(){},query:async sql=>{
  calls.push(sql);
  if(/pg_advisory|BEGIN|ROLLBACK|COMMIT/.test(sql))return {rows:[],rowCount:0};
  if(/FROM tri_mentor_requests WHERE id=/.test(sql))return {rows:[],rowCount:0};
  if(/UPDATE tri_mentor_requests/.test(sql))return {rows:[],rowCount:0};
  if(/session_id=\$1 AND owner_email=\$2 AND status='pending'/.test(sql))return {rows:[],rowCount:0};
  if(/GROUP BY model/.test(sql))return {rows:[{model:'gemini-2.5-pro',input_tokens:'0',output_tokens:'1000000',search_queries:0}]};
  if(/count\(\*\)::int AS n/.test(sql))return {rows:[{n:0}]};
  return {rows:[{daily:0,monthly:0,research_daily:0,research_monthly:0}]};
 }};
 const budget=createMentorBudget({connect:async()=>client,query:async()=>({rows:[]})},env);
 const requestId='11111111-1111-4111-8111-111111111111';
 await assert.rejects(budget.reserve('dono@teste.com','22222222-2222-4222-8222-222222222222',requestId),err=>err.statusCode===429&&/orçamento mensal/.test(err.message));
 assert.ok(!calls.some(sql=>/INSERT INTO tri_mentor_requests/.test(sql)),'não deve registrar a pergunta');
});

test('fallback de modelo é informado pelo provedor',async()=>{
 const calls=[];
 const provider=createMentorProvider({GEMINI_API_KEY:'x',TRIFORCE_MENTOR_MODEL:'gemini-primario'},()=>({models:{generateContent:async args=>{
  calls.push(args.model);
  if(args.model==='gemini-primario')throw Object.assign(new Error('indisponível'),{status:429});
  return {text:JSON.stringify({answer:'ok'}),usageMetadata:{promptTokenCount:10,candidatesTokenCount:5,cachedContentTokenCount:7}};
 }}}));
 const result=await provider.answer({question:'Oi',history:[],context:{records:[]}});
 assert.equal(result.model,'gemini-2.5-flash');assert.equal(result.fallbackFrom,'gemini-primario');assert.equal(result.cachedTokens,7);
 assert.equal(calls[0],'gemini-primario');
});

test('sem fallback, fallbackFrom é nulo',async()=>{
 const provider=createMentorProvider({GEMINI_API_KEY:'x',TRIFORCE_MENTOR_MODEL:'gemini-2.5-flash'},()=>({models:{generateContent:async()=>({text:JSON.stringify({answer:'ok'})})}}));
 const result=await provider.answer({question:'Oi',history:[],context:{records:[]}});
 assert.equal(result.fallbackFrom,null);
});
