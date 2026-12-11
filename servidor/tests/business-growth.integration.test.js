import test from 'node:test';
import assert from 'node:assert/strict';
import pg from 'pg';
import {readFile} from 'node:fs/promises';
import {createBusinessService} from '../src/business/service.js';

const url=process.env.TEST_BUSINESS_DATABASE_URL;
test('jornada de crescimento: migração, propostas, entrega, resultado, caixa e isolamento',{skip:!url},async t=>{
  if(!new URL(url).pathname.startsWith('/test_'))throw new Error('Use um banco test_ isolado.');
  const db=new pg.Pool({connectionString:url,max:5});
  try{
    const sql=await readFile(new URL('../scripts/migrations/triforce_business.sql',import.meta.url),'utf8');
    const growth=await readFile(new URL('../scripts/migrations/business_growth.sql',import.meta.url),'utf8');
    await db.query(sql);await db.query(growth);await db.query(growth);
    const service=createBusinessService(db),owner=`growth-${Date.now()}@example.test`,other='outside@example.test';
    const infraFields={entity:'infrastructure',name:'Infra fictícia',client:'Cliente legado',environment:'desenvolvimento',status:'planejada',market:'Serviços',niche:'CT',pains:'Retenção',mechanism:'Processos',offer_definition:'Crescimento'};
    const infra=await service.save(owner,infraFields);
    await db.query(growth);await db.query(growth);
    let data=await service.list(owner);
    assert.equal(data.clients.length,1);assert.equal(data.journeys.length,1);assert.equal(data.journeys[0].stage,'diagnostico');
    const client=data.clients[0];
    const journey={infrastructure_id:infra.id,client_id:client.id,stage:'diagnostico',execution_mode:'planejamento',bottleneck:'Perda de alunos',goal:'Aumentar retenção'};
    const terms={setup:30000,monthly:3000,fee_percent:10,growth_goal:'Crescer receita recebida',scope:'Retenção e conversão',metric:'Receita incremental',baseline:'Média mensal anterior de 10000',fee_basis:'Receita incremental recebida, sem estornos',measurement:'Financeiro conferido',settlement_period:'Mensal'};
    await t.test('vínculos rejeitam outras contas e avanço sem comprovação',async()=>{
      const foreign=await service.saveClient(other,{name:'Outro cliente',status:'ativo'});
      await assert.rejects(service.saveJourney(owner,{...journey,client_id:foreign.id}),/indisponível/);
      await assert.rejects(service.saveJourney(owner,{...journey,stage:'operacao'}),/aceite/);
      await service.saveJourney(owner,journey);
      await service.saveClient(owner,{id:client.id,name:'Cliente atualizado',status:'ativo'});
      assert.equal((await service.list(owner)).infrastructures[0].client,'Cliente atualizado');
    });
    let proposal;
    await t.test('versões concorrentes são únicas, termos são preservados e aceite é idempotente',async()=>{
      const created=await Promise.all([service.createProposal(owner,{infrastructure_id:infra.id,title:'Proposta A',terms}),service.createProposal(owner,{infrastructure_id:infra.id,title:'Proposta B',terms:{...terms,monthly:4000}})]);
      data=await service.list(owner);assert.deepEqual(data.proposals.map(p=>p.revision).sort(),[1,2]);
      proposal=data.proposals.find(p=>p.id===created[0].id);
      await service.save(owner,{...infraFields,id:infra.id,commercial:{setup:40000,monthly:8000}});
      assert.equal((await service.list(owner)).proposals.find(p=>p.id===proposal.id).terms.monthly,3000);
      await assert.rejects(service.acceptProposal(other,{id:proposal.id,evidence:'Não autorizado'}),/indisponível/);
      await assert.rejects(service.acceptProposal(owner,{id:proposal.id,evidence:''}),/obrigatórios/);
      await service.acceptProposal(owner,{id:proposal.id,evidence:'Aceite fictício registrado'});
      await service.acceptProposal(owner,{id:proposal.id,evidence:'Outra evidência'});
      assert.equal((await service.list(owner)).proposals.find(p=>p.id===proposal.id).acceptance_evidence,'Aceite fictício registrado');
      await assert.rejects(service.saveJourney(owner,{...journey,client_id:null}),/trocar de cliente/);
    });
    await t.test('operação exige implantação e sistema vinculado mantém mapa sem ativar runtime',async()=>{
      const system=await service.save(owner,{entity:'system',name:'Processo',status:'rascunho',stages:[{id:'entrada',name:'Entrada',transitions:[]}]});
      await service.linkSystem(owner,{infrastructure_id:infra.id,system_id:system.id});
      await assert.rejects(service.linkSystem(other,{infrastructure_id:infra.id,system_id:system.id}),/indisponível/);
      assert.equal((await service.list(owner)).system_links.length,1);
      await assert.rejects(service.saveJourney(owner,{...journey,stage:'operacao'}),/implantação/);
      await service.saveJourney(owner,{...journey,stage:'operacao',execution_mode:'regras',responsible:'Operador',delivery_evidence:'Teste fictício do fluxo'});
      await assert.rejects(service.saveJourney(owner,{...journey,stage:'resultado',execution_mode:'regras',responsible:'Operador',delivery_evidence:'Teste'}),/Valide/);
    });
    await t.test('resultado não atribui fee automaticamente e exige validação e métrica contratada',async()=>{
      const result={infrastructure_id:infra.id,period:'2026-10-01',metric:'Receita incremental',unit:'R$',baseline:10000,observed:12000,target:13000,direction:'aumentar',evidence:'Extrato fictício',status:'registrado'};
      const saved=await service.saveResult(owner,result);
      assert.equal((await service.list(owner)).results[0].fee_estimate,null);
      await assert.rejects(service.saveResult(owner,{...result,id:saved.id,eligible_result:2000,proposal_id:proposal.id,attribution:'Conferido'}),/validado/);
      await assert.rejects(service.saveResult(owner,{...result,id:saved.id,metric:'Outra métrica',status:'validado',reviewer:'Dono',eligible_result:2000,proposal_id:proposal.id,attribution:'Conferido'}),/métrica/);
      await service.saveResult(owner,{...result,id:saved.id,status:'validado',reviewer:'Dono',eligible_result:2000,proposal_id:proposal.id,attribution:'Resultado elegível conferido e sem estornos'});
      const measured=(await service.list(owner)).results[0];assert.equal(measured.delta,2000);assert.equal(measured.change_percent,20);assert.equal(measured.fee_estimate,200);
      await service.saveJourney(owner,{...journey,stage:'expansao',execution_mode:'regras',responsible:'Operador',delivery_evidence:'Entrega conferida'});
    });
    await t.test('caixa separa previsão, recebimentos e custos sem duplicar referência',async()=>{
      const entry={infrastructure_id:infra.id,occurred_on:'2026-10-14',kind:'entrada',category:'setup',amount:30000,status:'previsto',description:'Setup fictício',reference:'TEST-001'};
      const saved=await service.saveFinance(owner,entry);
      await assert.rejects(service.saveFinance(owner,entry),/duplicado/);
      await service.saveFinance(owner,{...entry,id:saved.id,status:'realizado'});
      for(const category of ['implantacao','trabalho','consumo','compartilhado','ferramentas'])await service.saveFinance(owner,{...entry,kind:'saida',category,reference:`TEST-${category}`,status:'realizado',amount:100});
      await service.saveFinance(owner,{...entry,kind:'entrada',category:'fee',amount:200,reference:'TEST-FEE',status:'previsto'});
      data=await service.list(owner);const month=data.financial_periods[0];assert.equal(month.income,30000);assert.equal(month.expenses,500);assert.equal(month.cash_balance,29500);assert.equal(month.planned_income,200);
      const fee=data.finance.find(row=>row.reference==='TEST-FEE');
      await service.saveFinance(owner,{...fee,status:'cancelado'});
      assert.equal((await service.list(owner)).financial_periods[0].planned_income,0);
      assert.ok(data.audit.length>0);
      assert.equal((await service.list(other)).finance.length,0);assert.equal((await service.list(other)).proposals.length,0);
      await assert.rejects(service.saveFinance(other,entry),/indisponível/);
      await assert.rejects(service.remove(owner,{entity:'infrastructure',id:infra.id}),/Arquive/);
      const clone=await service.clone(owner,{id:infra.id,name:'Novo cliente'});
      data=await service.list(owner);assert.equal(data.proposals.filter(p=>p.infrastructure_id===clone.id).length,0);assert.equal(data.results.filter(p=>p.infrastructure_id===clone.id).length,0);
    });
  }finally{await db.end();}
});
