import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {mentorPrompt} from '../src/mentor/provider.js';
import {RISKY_ACTION_TYPES} from '../src/mentor/action-guard.js';

// Lê o arquivo como texto: importar as rotas abriria pools e criaria schemas no banco, o que um teste não deve fazer.
const source=readFileSync(new URL('../src/routes/triforce_mentor_actions.js',import.meta.url),'utf8');
const handlerTypes=[...source.matchAll(/^    ([a-z_]+): \{$/gm)].map(m=>m[1]);
const promptTypes=[...new Set([...mentorPrompt.matchAll(/\{"type":"([a-z_]+)"/g)].map(m=>m[1]))].filter(t=>!t.startsWith('infra_'));

test('o arquivo de handlers registra ações',()=>{
 assert.ok(handlerTypes.length>=40,`só ${handlerTypes.length} handlers encontrados`);
 assert.equal(new Set(handlerTypes).size,handlerTypes.length,'tipo de ação duplicado');
});

test('todo tipo de ação do prompt tem handler (prompt e execução não divergem)',()=>{
 assert.deepEqual(promptTypes.filter(t=>!handlerTypes.includes(t)),[]);
});

test('todo handler está documentado no prompt',()=>{
 assert.deepEqual(handlerTypes.filter(t=>!promptTypes.includes(t)),[]);
});

// Lê os arquivos como texto (sem importar rotas): confere que cada `xMutations['chave']` existe no arquivo de onde o mapa é importado.
test('toda mutation chamada pelas ações existe no mapa importado',()=>{
 const base=new URL('../src/routes/',import.meta.url);
 const broken=[];
 for(const name of ['triforce_mentor_actions.js','triforce_mentor_routes.js']){
  const text=readFileSync(new URL(name,base),'utf8');
  const fileOf={};
  for(const m of text.matchAll(/import \{([^}]+)\} from '\.\/([a-z_]+\.js)'/g))for(const n of m[1].split(',').map(x=>x.trim().split(' as ')[0]))fileOf[n]=m[2];
  for(const m of text.matchAll(/(\w+Mutations)\['([^']+)'\]/g)){
   const src=fileOf[m[1]];
   const ok=src&&readFileSync(new URL(src,base),'utf8').includes(`'${m[2]}':`);
   if(!ok)broken.push(`${name}: ${m[1]}['${m[2]}'] (mapa de ${src})`);
  }
 }
 assert.deepEqual([...new Set(broken)],[]);
});

test('toda ação sensível conhecida tem handler',()=>{
 for(const t of RISKY_ACTION_TYPES)if(!t.startsWith('infra_'))assert.ok(handlerTypes.includes(t),`ação sensível sem handler: ${t}`);
});
