import test from 'node:test';
import assert from 'node:assert/strict';
import pg from 'pg';
import {createMemoryService} from '../src/mentor/memory-service.js';
import {selectMemoryContext} from '../src/mentor/memory-context.js';
import {buildMentorContext} from '../src/mentor/context.js';
const url=process.env.TEST_MEMORY_DATABASE_URL;
test('memórias: persistência, filtro, revisão, isolamento e contexto do Mentor',{skip:!url},async t=>{
 assert.match(new URL(url).pathname,/^\/test_memory/);
 const db=new pg.Pool({connectionString:url}),service=createMemoryService(db),owner='a@example.test',other='b@example.test';
 try{
  await service.ready();await service.ready();
  let entry;
  const values={revision:0,title:'Estratégia do negócio',body:'Priorizar retenção antes de novos canais.',category:'estrategia',scope:'business',priority:'high',tags:['retenção'],source:'Reunião de planejamento',use_in_mentor:true};
  await t.test('começa vazia sem fatos artificiais e persiste o cadastro',async()=>{
   assert.equal((await service.list(owner)).total,0);entry=await service.save(owner,values);
   assert.equal(entry.revision,1);assert.equal((await createMemoryService(db).list(owner)).entries[0].body,values.body);
  });
  await t.test('busca, categoria e área respeitam a conta',async()=>{
   assert.equal((await service.list(owner,{search:'retenção',scope:'business',category:'estrategia'})).total,1);
   assert.equal((await service.list(owner,{scope:'financeiro'})).total,0);
   assert.equal((await service.list(other)).total,0);
   await assert.rejects(service.save(other,{...entry,body:'Sobrescrever'}),/indisponível/);
   await assert.rejects(service.remove(other,entry),/indisponível/);
  });
  await t.test('editar e fixar não sobrescrevem uma revisão recente',async()=>{
   const updated=await service.save(owner,{...entry,pinned:true,body:'Crescer com retenção e margem.'});
   await assert.rejects(service.save(owner,{...entry,pinned:false}),/outra sessão/);
   entry=updated;assert.equal(entry.pinned,true);assert.equal(entry.revision,2);
  });
  let hidden;
  await t.test('somente memórias habilitadas e do escopo entram no contexto',async()=>{
   hidden=await service.save(owner,{...values,title:'Não enviar ao Mentor',body:'SEGREDO DESABILITADO',use_in_mentor:false});
   await service.save(other,{...values,title:'Outro usuário',body:'SEGREDO OUTRA CONTA'});
   const context=await selectMemoryContext(db,owner,'Como crescer com retenção?','business');
   assert.equal(context.records.length,1);assert.equal(context.records[0].data.title,entry.title);
   assert.ok(!JSON.stringify(context).includes('SEGREDO'));
   assert.equal((await selectMemoryContext(db,owner,'Meu saldo','financeiro')).records.length,0);
  });
  await t.test('memórias viram fontes do Mentor com limite de contexto e credenciais removidas',async()=>{
   await service.save(owner,{...values,title:'Credencial em anotação',scope:'geral',body:'Chave fictícia: AIza'+'x'.repeat(36)});
   const context=await buildMentorContext({alinhamento:db},owner,'retenção','business');
   assert.ok(context.records.some(row=>row.source==='tri_memory_entries'));
   assert.ok(context.coverage.some(row=>row.source==='tri_memory_entries'&&row.available));
   assert.ok(!JSON.stringify(context.records).includes('AIza'));
   assert.ok(context.records.every(row=>/^S\d+$/.test(row.id)));
   assert.ok(JSON.stringify(context.records).length<9000);
  });
  await t.test('desabilitar e excluir retiram o registro da seleção futura',async()=>{
   entry=await service.save(owner,{...entry,use_in_mentor:false});
   const context=await selectMemoryContext(db,owner,'retenção','business');
   assert.ok(!context.records.some(row=>row.data.id===entry.id));
   await service.remove(owner,entry);
   assert.equal((await service.list(owner,{search:'Estratégia do negócio'})).total,0);
   await assert.rejects(service.remove(owner,entry),/indisponível/);
  });
  await t.test('valores inválidos e paginação indevida são recusados',async()=>{
   await assert.rejects(service.save(owner,{...values,tags:['x'.repeat(41)]}),/40 caracteres/);
   await assert.rejects(service.save(owner,{...values,use_in_mentor:'true'}),/Opção/);
   await assert.rejects(service.save(owner,{...values,category:'__proto__'}),/inválida/);
   await assert.rejects(service.list(owner,{offset:-1}),/Página/);
   assert.equal((await service.list(owner,{search:hidden.title})).total,1);
  });
  await t.test('mais de uma página é consultável sem misturar contas',async()=>{
   for(let i=0;i<53;i++)await service.save(owner,{...values,title:`Página ${i}`,tags:['paginação'],use_in_mentor:false,pinned:i===0});
   const first=await service.list(owner,{search:'Página'}),second=await service.list(owner,{search:'Página',offset:50});
   assert.equal(first.total,53);assert.equal(first.entries.length,50);assert.equal(first.next,50);
   assert.equal(first.entries[0].pinned,true);assert.equal(second.entries.length,3);assert.equal(second.next,null);
   assert.equal((await service.list(other,{search:'Página'})).total,0);
  });
 }finally{await db.end();}
});
