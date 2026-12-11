import test from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import pg from 'pg';
import {createMarketService} from '../src/business/market-service.js';
const url=process.env.TEST_MARKETS_DATABASE_URL;
test('mercados: cadastro, vínculos, arquivo, revisão e isolamento',{skip:!url},async t=>{
 assert.match(new URL(url).pathname,/^\/test_markets/);
 const db=new pg.Pool({connectionString:url}),service=createMarketService(db),owner='owner@example.test',other='other@example.test';
 try{
  for(const name of ['triforce_business','business_growth','business_markets','business_markets'])await db.query(await readFile(new URL(`../scripts/migrations/${name}.sql`,import.meta.url),'utf8'));
  const infra=randomUUID(),second=randomUUID(),outside=randomUUID();
  await db.query("INSERT INTO aln_business_infrastructures(id,owner_email,name,market) VALUES($1,$2,'CT fictício','Texto legado'),($3,$2,'Outra infra',''),($4,$5,'Outra conta','')",[infra,owner,second,outside,other]);
  let market,another;
  await t.test('cadastro começa vazio e registra pesquisa informada',async()=>{
   assert.equal((await service.list(owner)).markets.length,0);
   market=await service.save(owner,{revision:0,name:'Academias',details:{audience:'Gestores de CT',niches:'Artes marciais'}});
   another=await service.save(owner,{revision:0,name:'Saúde e bem-estar',details:{}});
   assert.equal(market.revision,1);assert.equal(market.details.audience,'Gestores de CT');
   await assert.rejects(service.save(owner,{revision:0,name:' academias '}),/Já existe/);
   await service.save(other,{revision:0,name:'Academias'});
  });
  await t.test('um mercado pode atender várias infraestruturas e vice-versa, sem duplicatas',async()=>{
   await Promise.all([1,2].map(()=>service.link(owner,{market_id:market.id,infrastructure_id:infra,linked:true})));
   await service.link(owner,{market_id:market.id,infrastructure_id:second,linked:true});
   await service.link(owner,{market_id:another.id,infrastructure_id:infra,linked:true});
   const result=await service.list(owner);assert.equal(result.links.length,3);assert.equal(result.markets.find(row=>row.id===market.id).infrastructure_count,2);
   assert.equal(result.infrastructures.find(row=>row.id===infra).market,'Texto legado');
  });
  await t.test('vínculos não cruzam contas e edição exige revisão atual',async()=>{
   await assert.rejects(service.link(other,{market_id:market.id,infrastructure_id:outside,linked:true}),/indisponível/);
   await assert.rejects(service.link(owner,{market_id:market.id,infrastructure_id:outside,linked:true}),/indisponível/);
   await assert.rejects(service.save(other,{...market,name:'Alterar'}),/indisponível/);
   const updated=await service.save(owner,{...market,details:{...market.details,pains:'Retenção'}});
   await assert.rejects(service.save(owner,{...market,name:'Edição antiga'}),/outra sessão/);market=updated;
   assert.equal((await service.list(other)).links.length,0);
  });
  await t.test('arquivo preserva vínculos e impede novos; remoção exige desvincular',async()=>{
   await assert.rejects(service.remove(owner,market),/Desvincule/);
   market=await service.save(owner,{...market,status:'arquivado'});
   await service.link(owner,{market_id:market.id,infrastructure_id:infra,linked:true});
   const third=randomUUID();await db.query("INSERT INTO aln_business_infrastructures(id,owner_email,name) VALUES($1,$2,'Nova infra')",[third,owner]);
   await assert.rejects(service.link(owner,{market_id:market.id,infrastructure_id:third,linked:true}),/Reative/);
   await service.link(owner,{market_id:market.id,infrastructure_id:infra,linked:false});
   await service.link(owner,{market_id:market.id,infrastructure_id:second,linked:false});
   await service.remove(owner,market);assert.ok(!(await service.list(owner)).markets.some(row=>row.id===market.id));
  });
  await t.test('auditoria registra alterações e financeiro permanece intacto',async()=>{
   const count=(await db.query("SELECT count(*)::int AS n FROM aln_business_growth_audit WHERE owner_email=$1 AND entity LIKE 'aln_business_market%'",[owner])).rows[0].n;
   assert.ok(count>=8);assert.equal((await db.query('SELECT count(*)::int AS n FROM aln_business_finance')).rows[0].n,0);
   await assert.rejects(service.link(owner,{market_id:another.id,infrastructure_id:infra,linked:'true'}),/inválido/);
  });
 }finally{await db.end();}
});
