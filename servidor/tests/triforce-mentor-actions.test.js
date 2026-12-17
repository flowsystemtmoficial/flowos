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

test('toda ação sensível conhecida tem handler',()=>{
 for(const t of RISKY_ACTION_TYPES)if(!t.startsWith('infra_'))assert.ok(handlerTypes.includes(t),`ação sensível sem handler: ${t}`);
});
