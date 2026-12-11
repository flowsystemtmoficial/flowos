import test from 'node:test';
import assert from 'node:assert/strict';
import {dataSourceState,createBusinessDataProjection} from '../src/infrastructure/data/business-projection.js';
import {infrastructureLayerSummary} from '../src/business/layers.js';
test('conector real cobre Dados sem validar a equipe nem alterar o plano manual',()=>{
 const layers={dados:{status:'pendente',plan:'Plano manual',owner:'Responsável',evidence:'Evidência manual'}};
 const source={id:'connection',state:'ready'};
 const summary=infrastructureLayerSummary(layers,[],[source]);
 assert.equal(summary.layers[0].module_count,1);assert.equal(summary.layers[0].status,'implantada');
 assert.equal(summary.layers[0].manual_status,'pendente');assert.equal(summary.validated,0);
 assert.equal(layers.dados.status,'pendente');assert.equal(summary.layers[0].plan,'Plano manual');
 assert.equal(summary.layers[1].module_count,0);
 assert.equal(infrastructureLayerSummary(layers,[],[]).layers[0].status,'pendente');
});
test('conexão revogada, falha e atraso não viram módulo ativo',()=>{
 const now=Date.now(),row={active:true,cursor:{},last_sync_at:new Date(now)};
 assert.equal(dataSourceState(row,true,new Date(now),now),'ready');
 assert.equal(dataSourceState(row,false,new Date(now),now),'revoked');
 assert.equal(dataSourceState({...row,last_error:'failure'},true,new Date(now),now),'error');
 assert.equal(dataSourceState(row,true,null,now),'unavailable');
 assert.equal(dataSourceState({...row,last_sync_at:new Date(now-1000000)},true,new Date(now),now),'stale');
 assert.equal(dataSourceState({...row,cursor:{run:'run'}},true,new Date(now),now),'syncing');
 const summary=infrastructureLayerSummary({},[],[{state:'revoked'}]);
 assert.equal(summary.layers[0].active_count,0);assert.equal(summary.layers[0].status,'pendente');
});
test('projeção é leitura por dono, revalida autorização e não expõe contagens revogadas',async()=>{
 let calls=0;
 const db={query:async(sql,args)=>{calls++;assert.equal(args[0],'owner@example.test');assert.ok(sql.includes('c.owner_email=$1'));return {rows:[{id:'one',app:'fitflow',active:true,record_count:50,datasets:{members:{available:true}},last_sync_at:new Date(),heartbeat_at:new Date()}]};}};
 const projection=createBusinessDataProjection(db,{fitflow:{authorized:async()=>false}},async()=>{});
 const first=await projection('owner@example.test'),second=await projection('owner@example.test');
 assert.equal(first.length,1);assert.equal(second.length,1);assert.equal(first[0].record_count,0);assert.equal(first[0].last_sync_at,null);assert.equal(first[0].state,'revoked');assert.equal(calls,2);
});
