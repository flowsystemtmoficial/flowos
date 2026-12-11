import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import pg from 'pg';
import {opportunityRating,opportunityValues} from '../src/business/opportunity-model.js';
import {createOpportunityService} from '../src/business/opportunity-service.js';
import {createCompanyService} from '../src/business/company-service.js';
test('quadrantes usam apenas os eixos; cinco notas ordenam sem representar ROI',()=>{
 for(let impact=1;impact<=5;impact++)for(let proximity=1;proximity<=5;proximity++){
  const scores={impact,revenue_proximity:proximity,frequency:1,ai_leverage:1,measurability:1};
  const expected=impact>=4?(proximity>=4?'q1':'q2'):(proximity>=4?'q4':'q3');
  assert.equal(opportunityRating(scores).quadrant,expected);
  assert.equal(opportunityRating({...scores,frequency:5,ai_leverage:5,measurability:5}).quadrant,expected);
 }
 assert.deepEqual(opportunityRating({impact:5}),{quadrant:null,rated_criteria:1,total_score:null});
 assert.equal(opportunityRating({impact:4,revenue_proximity:4}).quadrant,'q1');
 for(const value of [0,6,1.5,'5'])assert.throws(()=>opportunityValues({title:'Teste',scores:{impact:value}}),/inteiras/);
 assert.throws(()=>opportunityValues({title:'Teste',due_date:'2026-02-31'}),/Prazo/);
});
const url=process.env.TEST_OPPORTUNITY_DATABASE_URL;
test('matriz: importação, escopo, revisão, classificação e plano de ação',{skip:!url},async t=>{
 assert.match(new URL(url).pathname,/^\/test_opportunity/);
 const db=new pg.Pool({connectionString:url});
 try{
  for(const name of ['triforce_business','business_growth','business_company_map','business_opportunities','business_opportunities'])await db.query(await readFile(new URL(`../scripts/migrations/${name}.sql`,import.meta.url),'utf8'));
  const owner='owner@example.test',other='other@example.test',id=randomUUID(),another=randomUUID(),outside=randomUUID();
  await db.query("INSERT INTO aln_business_infrastructures(id,owner_email,name) VALUES($1,$2,'CT fictício'),($3,$2,'Outra infra'),($4,$5,'Outra conta')",[id,owner,another,outside,other]);
  const companies=createCompanyService(db),service=createOpportunityService(db),args={infrastructure_id:id};
  const process=await companies.saveProcess(owner,{...args,revision:0,area_id:'vendas',activity_id:'vendas_7',applicability:'aplica',details:{bottleneck:'Interessados sem retorno',ai_opportunity:'Acompanhar interessados no WhatsApp'}});
  await companies.saveProcess(owner,{...args,revision:0,area_id:'rh',activity_id:'rh_1',applicability:'nao_aplica',details:{not_applicable_reason:'Ainda não contrata',ai_opportunity:'Não importar esta ideia'}});
  let imported;
  await t.test('importações repetidas e concorrentes não duplicam nem inventam notas',async()=>{
   const results=await Promise.all([service.importProcesses(owner,args),service.importProcesses(owner,args)]);
   assert.equal(results.reduce((sum,row)=>sum+row.created,0),1);
   const matrix=await service.get(owner,args);imported=matrix.opportunities[0];
   assert.equal(matrix.opportunities.length,1);assert.equal(imported.quadrant,null);assert.equal(imported.total_score,null);
   assert.equal(imported.source_process_id,process.id);assert.equal(imported.details.proposal,'Acompanhar interessados no WhatsApp');
  });
  await t.test('outra conta e processo de outra infraestrutura são bloqueados',async()=>{
   await assert.rejects(service.get(other,args),/indisponível/);
   await assert.rejects(service.importProcesses(other,args),/indisponível/);
   await assert.rejects(service.save(other,{...args,revision:0,title:'Outra conta'}),/indisponível/);
   await assert.rejects(service.save(owner,{infrastructure_id:another,revision:0,title:'Origem errada',source_process_id:process.id}),/origem indisponível/);
  });
  const scores={impact:5,revenue_proximity:5,frequency:4,ai_leverage:4,measurability:5};
  await t.test('classificação e soma são calculadas no servidor, não recebidas do cliente',async()=>{
   const row=await service.save(owner,{...imported,...args,scores,state:'avaliada',quadrant:'q3',total_score:999,details:{...imported.details,rationale:'Conversão de interessados com indicador de matrícula'}});
   assert.equal(row.quadrant,'q1');assert.equal(row.total_score,23);assert.equal(row.revision,2);
   await assert.rejects(service.save(owner,{...imported,...args,scores}),/outra sessão/);
  });
  await t.test('mudança na origem é sinalizada sem apagar avaliação ou reimportar',async()=>{
   await companies.saveProcess(owner,{...process,details:{...process.details,ai_opportunity:'Proposta alterada no processo'}});
   assert.equal((await service.importProcesses(owner,args)).created,0);
   const row=(await service.get(owner,args)).opportunities[0];
   assert.equal(row.source_changed,true);assert.equal(row.total_score,23);
   assert.equal(row.details.proposal,'Acompanhar interessados no WhatsApp');
  });
  await t.test('plano exige responsável e indicador; conclusão exige evidência',async()=>{
   const row=(await service.get(owner,args)).opportunities[0];
   await assert.rejects(service.save(owner,{...row,...args,state:'planejada'}),/plano de ação/);
   const planned={...row,...args,state:'em_teste',due_date:'2026-11-15',details:{...row.details,responsible:'Gestor',metric:'Matrículas por interessado',action_plan:'Testar retorno com grupo autorizado'}};
   const saved=await service.save(owner,planned);assert.equal(saved.state,'em_teste');
   await assert.rejects(service.save(owner,{...saved,...args,state:'concluida'}),/evidência/);
   const count=(await db.query('SELECT count(*)::int AS n FROM aln_business_growth_audit WHERE owner_email=$1 AND entity=$2',[owner,'aln_business_opportunities'])).rows[0].n;
   assert.ok(count>=3);
  });
  await t.test('novas ideias podem compartilhar processo e não mudam faturamento',async()=>{
   await service.save(owner,{...args,revision:0,title:'Outro experimento no mesmo processo',source_process_id:process.id});
   assert.equal((await service.get(owner,args)).opportunities.length,2);
   assert.equal((await db.query('SELECT count(*)::int AS n FROM aln_business_finance')).rows[0].n,0);
   assert.equal((await service.get(other,{infrastructure_id:outside})).opportunities.length,0);
  });
 }finally{await db.end();}
});
