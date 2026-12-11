import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
import pg from 'pg';
import {createCompanyService} from '../src/business/company-service.js';
import {companyAreas,companySummary} from '../src/business/company-catalog.js';
const url=process.env.TEST_COMPANY_DATABASE_URL;
test('mapa da empresa: catálogo, operação real, revisões, auditoria e isolamento',{skip:!url},async t=>{
 assert.match(new URL(url).pathname,/^\/test_company/);
 const db=new pg.Pool({connectionString:url});
 try{
  for(const name of ['triforce_business','business_growth','business_company_map','business_company_map'])await db.query(await readFile(new URL(`../scripts/migrations/${name}.sql`,import.meta.url),'utf8'));
  const owner='owner@example.test',other='other@example.test',infra=randomUUID(),second=randomUUID();
  await db.query("INSERT INTO aln_business_infrastructures(id,owner_email,name) VALUES($1,$2,'CT fictício'),($3,$4,'Outra empresa')",[infra,owner,second,other]);
  const service=createCompanyService(db),base={infrastructure_id:infra,revision:0};
  await t.test('catálogo completo não inventa como o CT funciona',async()=>{
   const map=await service.get(owner,base);
   assert.equal(map.areas.length,9);assert.equal(map.value_stages.length,6);
   assert.equal(map.summary.total,companyAreas.flatMap(row=>row.activities).length);
   assert.equal(map.summary.mapped,0);assert.deepEqual(map.processes,[]);assert.deepEqual(map.map.profile,{});
   assert.equal((await db.query('SELECT count(*)::int AS n FROM aln_business_company_maps')).rows[0].n,0);
  });
  await t.test('outra conta não lê nem altera o mapa',async()=>{
   await assert.rejects(service.get(other,base),/indisponível/);
   await assert.rejects(service.saveProfile(other,{...base,profile:{segment:'Teste'}}),/indisponível/);
   await assert.rejects(service.saveProcess(other,{...base,area_id:'vendas',activity_id:'vendas_1',details:{}}),/indisponível/);
  });
  await t.test('perfil e transições do fluxo preservam o registro informado',async()=>{
   const row=await service.saveProfile(owner,{...base,profile:{segment:'Academia',customer:'Adultos do bairro'},value_flow:{vendas:{description:'Convida para aula experimental',handoff:'Recepção envia matrícula para o professor'}}});
   assert.equal(row.revision,1);
   const result=await service.get(owner,base);
   assert.equal(result.map.value_flow.vendas.handoff,'Recepção envia matrícula para o professor');
   assert.deepEqual((await service.get(other,{infrastructure_id:second})).map.profile,{});
  });
  let process;
  await t.test('mapeado exige responsável, passo a passo, entradas e entregas',async()=>{
   process=await service.saveProcess(owner,{...base,area_id:'vendas',activity_id:'vendas_7',applicability:'aplica',priority:'alta',details:{responsible:'Recepção',flow:'Consulta interessados e retorna em um dia',inputs:'Contato interessado',outputs:'Retorno registrado',bottleneck:'Contatos esquecidos',ai_opportunity:'Lembrete de retorno'}});
   const result=await service.get(owner,base);
   assert.equal(result.summary.mapped,1);assert.equal(result.summary.bottlenecks,1);
   assert.equal(result.processes[0].mapped,true);
   assert.equal(result.processes[0].maturity,'desconhecida');
   assert.equal(companySummary([{...process,details:{flow:'Somente um texto'}}]).mapped,0);
  });
  await t.test('revisão antiga não sobrescreve edição de outra sessão',async()=>{
   await assert.rejects(service.saveProfile(owner,{...base,profile:{segment:'Sobrescrever'}}),/outra sessão/);
   const writes=await Promise.allSettled([1,2].map(n=>service.saveProcess(owner,{...process,revision:1,details:{...process.details,bottleneck:`Revisão ${n}`}})));
   assert.equal(writes.filter(row=>row.status==='fulfilled').length,1);
   assert.equal(writes.filter(row=>row.status==='rejected').length,1);
  });
  await t.test('não se aplica exige motivo; automação existente exige evidência',async()=>{
   const args={...base,area_id:'marketing',activity_id:'marketing_1'};
   await assert.rejects(service.saveProcess(owner,{...args,applicability:'nao_aplica'}),/por que/);
   await assert.rejects(service.saveProcess(owner,{...args,maturity:'automatizada'}),/evidência/);
   await service.saveProcess(owner,{...args,applicability:'nao_aplica',details:{not_applicable_reason:'Ainda não faz parte da operação'}});
   assert.equal((await service.get(owner,base)).summary.not_applicable,1);
  });
  await t.test('atividade personalizada pertence à área e não substitui o catálogo',async()=>{
   await assert.rejects(service.saveProcess(owner,{...base,area_id:'financeiro',activity_id:'vendas_1'}),/inválida/);
   await service.saveProcess(owner,{...base,area_id:'rh',activity_id:`custom_${randomUUID()}`,name:'Integração de instrutores',details:{flow:'Rotina informada'}});
   assert.equal((await service.get(owner,base)).summary.total,companyAreas.flatMap(row=>row.activities).length+1);
  });
  await t.test('histórico é auditado e impede exclusão acidental da infraestrutura',async()=>{
   const audit=(await db.query("SELECT count(*)::int AS n FROM aln_business_growth_audit WHERE owner_email=$1 AND entity LIKE 'aln_business_company_%'",[owner])).rows[0].n;
   assert.ok(audit>=5);
   await assert.rejects(db.query('DELETE FROM aln_business_infrastructures WHERE id=$1',[infra]),error=>['23503','23001'].includes(error.code));
   assert.equal((await service.get(owner,base)).infrastructure.name,'CT fictício');
  });
 }finally{await db.end();}
});
