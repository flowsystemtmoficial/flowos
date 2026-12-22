import test from 'node:test';
import assert from 'node:assert/strict';
import {createSystemWorkspaceService,IMOBGROWTH_INFRA_SEED,IMOBGROWTH_KEY,GROWTH_RESTAURANTE_KEY,GROWTH_RESTAURANTE_MARKET_NAME} from '../src/business/system-workspace.js';
import {createBusinessService} from '../src/business/service.js';
import {createMarketService,marketFields} from '../src/business/market-service.js';
import {BUSINESS_LAYERS} from '../src/business/layers.js';

const OWNER='dono@teste.com';
const ID_A='11111111-1111-4111-8111-111111111111';
const ID_B='22222222-2222-4222-8222-222222222222';

// Banco falso em memória: entende só as consultas do serviço de workspace do sistema.
const fakeDb=(seed={})=>{
  const state={infras:[...(seed.infras||[])],markets:[...(seed.markets||[])],links:[...(seed.links||[])]};
  let seq=0;
  const nextId=()=>`00000000-0000-4000-8000-${String(++seq).padStart(12,'0')}`;
  const norm=value=>String(value||'').trim().toLowerCase();
  const byAge=(a,b)=>String(a.created_at||'').localeCompare(String(b.created_at||''));
  const query=async(sql,p=[])=>{
    const s=sql.replace(/\s+/g,' ').trim();
    if(['BEGIN','COMMIT','ROLLBACK'].includes(s))return {rows:[]};
    if(s.startsWith('SELECT id FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key=$2'))
      return {rows:state.infras.filter(i=>i.owner_email===p[0]&&i.system_key===p[1])};
    if(s.startsWith('SELECT id FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key IS NULL'))
      return {rows:state.infras.filter(i=>i.owner_email===p[0]&&!i.system_key&&new RegExp(String(p[1]).replace(/%/g,'.*'),'i').test(i.name)).sort(byAge).slice(0,1)};
    if(s.startsWith('UPDATE aln_business_infrastructures SET system_key')){
      const row=state.infras.find(i=>i.id===p[0]&&i.owner_email===p[1]&&!i.system_key);if(row)row.system_key=p[2];return {rows:row?[row]:[]};
    }
    if(s.startsWith('INSERT INTO aln_business_infrastructures')){
      const [owner_email,name,description,environment,status,market,niche,pains,mechanism,offer_definition,layers,system_key]=p;
      const row={id:nextId(),owner_email,name,description,environment,status,market,niche,pains,mechanism,offer_definition,layers:JSON.parse(layers),system_key,created_at:'9999'};
      state.infras.push(row);return {rows:[row]};
    }
    if(s.startsWith('SELECT id FROM aln_business_markets WHERE owner_email=$1 AND system_key=$2'))
      return {rows:state.markets.filter(m=>m.owner_email===p[0]&&m.system_key===p[1])};
    if(s.startsWith('SELECT m.id FROM aln_business_markets m')){
      const linked=m=>state.links.some(l=>l.owner_email===m.owner_email&&l.market_id===m.id&&l.infrastructure_id===p[1]);
      const named=m=>norm(m.name)===norm(p[2]);
      return {rows:state.markets.filter(m=>m.owner_email===p[0]&&!m.system_key&&(named(m)||linked(m)))
        .sort((a,b)=>Number(named(b))-Number(named(a))||byAge(a,b)).slice(0,1)};
    }
    if(s.startsWith('UPDATE aln_business_markets SET system_key')){
      const row=state.markets.find(m=>m.id===p[0]&&m.owner_email===p[1]&&!m.system_key);if(row)row.system_key=p[2];return {rows:row?[row]:[]};
    }
    if(s.startsWith('INSERT INTO aln_business_markets')){
      const row={id:nextId(),owner_email:p[0],name:p[1],details:JSON.parse(p[2]),status:'ativo',system_key:p[3],created_at:'9999'};
      state.markets.push(row);return {rows:[row]};
    }
    if(s.startsWith('INSERT INTO aln_business_market_links')){
      if(!state.links.some(l=>l.owner_email===p[0]&&l.infrastructure_id===p[1]&&l.market_id===p[2]))state.links.push({owner_email:p[0],infrastructure_id:p[1],market_id:p[2]});
      return {rows:[]};
    }
    throw new Error(`SQL inesperado no teste: ${s}`);
  };
  return {state,pool:{connect:async()=>({query,release(){}}),query}};
};

test('ensureImobGrowth cria infraestrutura, mercado e vínculo do zero',async()=>{
  const {state,pool}=fakeDb();
  const result=await createSystemWorkspaceService(pool).ensureImobGrowth(OWNER);
  assert.equal(state.infras.length,1);assert.equal(state.markets.length,1);assert.equal(state.links.length,1);
  const [infra]=state.infras,[market]=state.markets;
  assert.deepEqual(result,{infrastructure_id:infra.id,market_id:market.id});
  assert.equal(infra.name,'ImobGrowth');assert.equal(infra.system_key,IMOBGROWTH_KEY);
  assert.equal(infra.market,'Imobiliário');assert.equal(infra.niche,IMOBGROWTH_INFRA_SEED.niche);
  assert.equal(infra.status,'planejada');assert.equal(infra.environment,'producao');
  for(const key of ['pains','mechanism','offer_definition'])assert.ok(infra[key].length>10,key);
  assert.deepEqual(Object.keys(infra.layers),BUSINESS_LAYERS.map(l=>l.id));
  assert.ok(Object.values(infra.layers).every(l=>l.status==='pendente'&&Array.isArray(l.items)));
  assert.equal(market.name,'Imobiliário');assert.equal(market.system_key,IMOBGROWTH_KEY);
  assert.deepEqual(Object.keys(market.details).sort(),Object.keys(marketFields).sort());
  const stats=JSON.parse(market.details.sector_context_json);
  assert.equal(stats.length,4);assert.ok(stats.every(s=>s.value==='—'&&s.label));
  assert.ok(Object.entries(market.details).every(([k,v])=>k==='sector_context_json'||v===''));
});

test('segunda chamada de ensureImobGrowth não duplica nada',async()=>{
  const {state,pool}=fakeDb();
  const service=createSystemWorkspaceService(pool);
  const first=await service.ensureImobGrowth(OWNER),second=await service.ensureImobGrowth(OWNER);
  assert.deepEqual(second,first);
  assert.equal(state.infras.length,1);assert.equal(state.markets.length,1);assert.equal(state.links.length,1);
});

test('adota infraestrutura "ImobGrowth" e mercado vinculado existentes sem alterar camadas',async()=>{
  const layers={dados:{status:'definida',plan:'CRM do corretor',owner:'',evidence:'',items:[{id:'x',type:'fonte',name:'CRM'}]}};
  const infra={id:ID_A,owner_email:OWNER,name:'ImobGrowth',market:'Imóveis',niche:'Meu nicho',layers,created_at:'2026-01-01'};
  const market={id:ID_B,owner_email:OWNER,name:'Mercado imobiliário SP',details:{notes:'meu'},status:'ativo',created_at:'2026-01-02'};
  const {state,pool}=fakeDb({infras:[{id:'outra',owner_email:OWNER,name:'Academia',created_at:'2025-01-01'},infra],markets:[market],
    links:[{owner_email:OWNER,infrastructure_id:ID_A,market_id:ID_B}]});
  const snapshot=JSON.stringify(layers);
  const result=await createSystemWorkspaceService(pool).ensureImobGrowth(OWNER);
  assert.deepEqual(result,{infrastructure_id:ID_A,market_id:ID_B});
  assert.equal(state.infras.length,2);assert.equal(state.markets.length,1);assert.equal(state.links.length,1);
  assert.equal(infra.system_key,IMOBGROWTH_KEY);assert.equal(JSON.stringify(infra.layers),snapshot);
  assert.equal(infra.market,'Imóveis');assert.equal(infra.niche,'Meu nicho');
  assert.equal(market.system_key,IMOBGROWTH_KEY);assert.deepEqual(market.details,{notes:'meu'});
});

test('Growth Restaurante convive com o ImobGrowth e é idempotente',async()=>{
  const {state,pool}=fakeDb();
  const service=createSystemWorkspaceService(pool);
  const imob=await service.ensureWorkspace(OWNER,IMOBGROWTH_KEY);
  const rest=await service.ensureWorkspace(OWNER,GROWTH_RESTAURANTE_KEY);
  assert.deepEqual(await service.ensureWorkspace(OWNER,GROWTH_RESTAURANTE_KEY),rest);
  assert.notEqual(rest.infrastructure_id,imob.infrastructure_id);assert.notEqual(rest.market_id,imob.market_id);
  assert.equal(state.infras.length,2);assert.equal(state.markets.length,2);assert.equal(state.links.length,2);
  const infra=state.infras.find(i=>i.system_key===GROWTH_RESTAURANTE_KEY),market=state.markets.find(m=>m.system_key===GROWTH_RESTAURANTE_KEY);
  assert.equal(infra.name,'ChefGrowth');assert.equal(infra.niche,'Restaurantes e bares');
  assert.equal(market.name,GROWTH_RESTAURANTE_MARKET_NAME);
});

test('Growth Restaurante adota o mercado "Alimentação e agronegócio" já cadastrado, sem alterar os dados',async()=>{
  const details={niches_json:'[{"name":"Restaurantes e bares"}]'};
  const market={id:ID_B,owner_email:OWNER,name:'Alimentação e agronegócio',details,status:'ativo',created_at:'2026-01-02'};
  const {state,pool}=fakeDb({markets:[market]});
  const result=await createSystemWorkspaceService(pool).ensureWorkspace(OWNER,GROWTH_RESTAURANTE_KEY);
  assert.equal(result.market_id,ID_B);assert.equal(state.markets.length,1);
  assert.equal(market.system_key,GROWTH_RESTAURANTE_KEY);assert.deepEqual(market.details,details);
});

test('workspace desconhecido é recusado',async()=>{
  const {pool}=fakeDb();
  await assert.rejects(createSystemWorkspaceService(pool).ensureWorkspace(OWNER,'outra-coisa'),e=>e.statusCode===400);
});

test('conflito de concorrência (23505) relê e devolve o workspace já criado',async()=>{
  const {state,pool}=fakeDb();
  const service=createSystemWorkspaceService(pool);
  const created=await service.ensureImobGrowth(OWNER);
  let raced=false;const original=pool.connect;
  pool.connect=async()=>{const db=await original();return {...db,query:async(sql,p)=>{
    if(!raced&&sql.includes('system_key=$2')&&sql.includes('aln_business_infrastructures')){raced=true;return {rows:[]};}
    if(sql.trim().startsWith('INSERT INTO aln_business_infrastructures'))throw Object.assign(new Error('duplicate'),{code:'23505'});
    return db.query(sql,p);
  }};};
  assert.deepEqual(await service.ensureImobGrowth(OWNER),created);
  assert.equal(state.infras.length,1);
});

test('infraestrutura do sistema não pode ser excluída',async()=>{
  const calls=[];
  const service=createBusinessService({query:async(sql,args)=>{calls.push(sql);
    if(sql.includes('SELECT system_key FROM aln_business_infrastructures'))return {rows:[{system_key:IMOBGROWTH_KEY}]};return {rows:[]};}});
  await assert.rejects(service.remove(OWNER,{entity:'infrastructure',id:ID_A}),e=>e.statusCode===409&&/sistema não pode ser excluída/.test(e.message));
  assert.ok(!calls.some(sql=>sql.startsWith('DELETE')));
});

const marketPool=rows=>{
  const executed=[];
  const query=async(sql,p)=>{executed.push(sql);
    if(sql.includes('FROM aln_business_markets WHERE id=$1'))return {rows:rows.market?[rows.market]:[]};
    if(sql.includes('FROM aln_business_infrastructures WHERE id=$1'))return {rows:rows.infra?[rows.infra]:[]};
    if(sql.startsWith('INSERT INTO aln_business_markets'))return {rows:[{id:ID_B,details:JSON.parse(p[2])}]};
    return {rows:[]};
  };
  return {executed,pool:{connect:async()=>({query,release(){}}),query}};
};

test('mercado do sistema não pode ser excluído nem desvinculado da infra do sistema',async()=>{
  const market={id:ID_B,owner_email:OWNER,revision:1,system_key:IMOBGROWTH_KEY,status:'ativo'};
  const infra={id:ID_A,owner_email:OWNER,system_key:IMOBGROWTH_KEY};
  const {executed,pool}=marketPool({market,infra});
  const service=createMarketService(pool);
  await assert.rejects(service.remove(OWNER,{id:ID_B,revision:1}),e=>e.statusCode===409);
  await assert.rejects(service.link(OWNER,{market_id:ID_B,infrastructure_id:ID_A,linked:false}),e=>e.statusCode===409);
  assert.ok(!executed.some(sql=>sql.startsWith('DELETE')));
  assert.deepEqual(await service.link(OWNER,{market_id:ID_B,infrastructure_id:ID_A,linked:true}),{linked:true});
  // Outra infra pode ser desvinculada do mercado do sistema.
  const other=marketPool({market,infra:{id:ID_A,owner_email:OWNER,system_key:null}});
  assert.deepEqual(await createMarketService(other.pool).link(OWNER,{market_id:ID_B,infrastructure_id:ID_A,linked:false}),{linked:false});
});

test('mercado aceita market_map_json e ai_journey_json como objeto e respeita o limite',async()=>{
  assert.equal(marketFields.market_map_json,120000);assert.equal(marketFields.ai_journey_json,60000);
  const service=createMarketService(marketPool({}).pool);
  const map={tamanho:{corretores:'—'},segmentos:[{nome:'Autônomos'}],players:[]},journey={etapas:[{nome:'Captação',ia:'Resposta imediata'}]};
  const saved=await service.save(OWNER,{name:'Imobiliário',revision:0,details:{market_map_json:map,ai_journey_json:journey}});
  assert.deepEqual(JSON.parse(saved.details.market_map_json),map);assert.deepEqual(JSON.parse(saved.details.ai_journey_json),journey);
  await assert.rejects(service.save(OWNER,{name:'Imobiliário',revision:0,details:{market_map_json:{big:'x'.repeat(120000)}}}),/até 120000/);
  await assert.rejects(service.save(OWNER,{name:'Imobiliário',revision:0,details:{ai_journey_json:'x'.repeat(60001)}}),/até 60000/);
});

test('FightGrowth adota o mercado "Fitness e performance" já cadastrado, sem duplicar', async () => {
  const { state, pool } = fakeDb({ markets: [{ id: ID_A, owner_email: OWNER, name: 'Fitness e performance', details: { niches_json: '[]' } }] });
  const service = createSystemWorkspaceService(pool);
  const first = await service.ensureWorkspace(OWNER, 'fightgrowth');
  const second = await service.ensureWorkspace(OWNER, 'fightgrowth');
  assert.equal(first.market_id, ID_A);
  assert.deepEqual(second, first);
  assert.equal(state.markets.length, 1);
  assert.equal(state.markets[0].system_key, 'fightgrowth');
  assert.equal(state.infras.length, 1);
  assert.equal(state.infras[0].name, 'FightGrowth');
});

test('AutoGrowth adota o mercado "Automotivo" já cadastrado, sem duplicar', async () => {
  const { state, pool } = fakeDb({ markets: [{ id: ID_A, owner_email: OWNER, name: 'Automotivo', details: { niches_json: '[]' } }] });
  const service = createSystemWorkspaceService(pool);
  const first = await service.ensureWorkspace(OWNER, 'autogrowth');
  const second = await service.ensureWorkspace(OWNER, 'autogrowth');
  assert.equal(first.market_id, ID_A);
  assert.deepEqual(second, first);
  assert.equal(state.markets.length, 1);
  assert.equal(state.markets[0].system_key, 'autogrowth');
  assert.equal(state.infras.length, 1);
  assert.equal(state.infras[0].name, 'AutoGrowth');
});

test('competitors_map_json é aceito e um save sem o campo não apaga os mapeamentos',async()=>{
  const details={market_map_json:'{"resumo":"x"}',ai_journey_json:'[]',competitors_map_json:'{"competitors":[{"nome":"A"}]}'};
  const market={id:ID_B,owner_email:OWNER,revision:1,system_key:IMOBGROWTH_KEY,status:'ativo',details};
  let written;
  const query=async(sql,p=[])=>{
    if(sql.startsWith('SELECT * FROM aln_business_markets'))return {rows:[market]};
    if(sql.startsWith('UPDATE aln_business_markets')){written=JSON.parse(p[1]);return {rows:[{...market,details:written}]};}
    return {rows:[]};
  };
  const service=createMarketService({connect:async()=>({query,release(){}}),query});
  await service.save(OWNER,{id:ID_B,revision:1,name:'Imobiliário',details:{description:'novo'}});
  for(const key of Object.keys(details))assert.equal(written[key],details[key],key);
  await service.save(OWNER,{id:ID_B,revision:1,name:'Imobiliário',details:{competitors_map_json:''}});
  assert.equal(written.competitors_map_json,'');
  assert.equal(marketFields.competitors_map_json,400000);
});
