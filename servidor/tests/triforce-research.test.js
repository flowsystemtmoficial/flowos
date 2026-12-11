import test from 'node:test';
import assert from 'node:assert/strict';
import {researchTopic,searchPublicTopic,publicWebUrl} from '../src/mentor/research.js';
import {createMentorProvider} from '../src/mentor/provider.js';
const grounded={text:'Dados públicos de academias.',candidates:[{groundingMetadata:{webSearchQueries:['academias Brasil'],groundingChunks:[{web:{uri:'https://example.org/pesquisa',title:'Pesquisa'}}],searchEntryPoint:{renderedContent:'<p>Google Search</p>'}}}],usageMetadata:{promptTokenCount:10,candidatesTokenCount:20}};
test('tema público valida tamanho e rejeita contatos, documentos e credenciais',()=>{
 assert.equal(researchTopic(' academias Ceará '),'academias Ceará');
 for(const topic of ['x'.repeat(401),'aluno teste@example.org','telefone +55 88 99999-9999','senha:segredo'])assert.throws(()=>researchTopic(topic));
 assert.equal(publicWebUrl('javascript:alert(1)'),null);
 assert.equal(publicWebUrl('https://127.0.0.1/private'),null);
 assert.equal(publicWebUrl('https://example.org/'),'https://example.org/');
});
test('grounding envia apenas o tema público, exige fontes e sugestões',async()=>{
 let payload;const client={models:{generateContent:async args=>{payload=args;return grounded;}}};
 const result=await searchPublicTopic(client,'test-model','academias Brasil');
 assert.equal(payload.config.tools[0].googleSearch instanceof Object,true);
 assert.equal(payload.config.responseMimeType,undefined);
 assert.equal(result.status,'searched');assert.equal(result.sources[0].id,'W1');assert.equal(result.queryCount,1);
 const missing=await searchPublicTopic({models:{generateContent:async()=>({text:'Conhecimento geral'})}},'test','academias');
 assert.equal(missing.status,'unverified');assert.deepEqual(missing.sources,[]);
});
test('busca separada não recebe contexto privado ou histórico; síntese cita só fontes recebidas',async()=>{
 const calls=[];const client={models:{generateContent:async args=>{
  calls.push(args);return calls.length===1?grounded:{text:JSON.stringify({answer:'Avaliação [S1] e [W1]. Inválida [W99].',sourceIds:['S1','W1','W99']}),usageMetadata:{promptTokenCount:30,candidatesTokenCount:40}};
 }}};
 const result=await createMentorProvider({},()=>client).answer({question:'Compare com a minha empresa',history:[{role:'user',body:'HISTÓRICO PRIVADO'}],context:{records:[{id:'S1',data:{name:'SEGREDO DA CONTA'}}]},researchTopic:'academias Brasil'});
 assert.ok(!JSON.stringify(calls[0]).includes('SEGREDO DA CONTA'));assert.ok(!JSON.stringify(calls[0]).includes('HISTÓRICO PRIVADO'));
 assert.ok(JSON.stringify(calls[1]).includes('SEGREDO DA CONTA'));assert.equal(calls[1].config.tools,undefined);
 assert.deepEqual(result.sourceIds,['S1','W1']);assert.ok(!result.answer.includes('[W99]'));
 assert.equal(result.inputTokens,40);assert.equal(result.outputTokens,60);
});
test('busca falha sem resposta fictícia e falha posterior preserva consumo conhecido',async()=>{
 let calls=0;const provider=createMentorProvider({},()=>({models:{generateContent:async()=>{
  if(++calls===1)throw new Error('falha pesquisa');return {text:JSON.stringify({answer:'Não consegui verificar fontes públicas.',sourceIds:[]})};
 }}}));
 const result=await provider.answer({question:'Pesquise',history:[],context:{records:[]},researchTopic:'academias'});
 assert.equal(result.research.status,'unavailable');
 calls=0;const failed=createMentorProvider({},()=>({models:{generateContent:async()=>++calls===1?grounded:{text:'incompleto',usageMetadata:{promptTokenCount:4,candidatesTokenCount:5}}}}));
 await assert.rejects(failed.answer({question:'Analise',history:[],context:{records:[]},researchTopic:'academias'}),error=>error.researchUsage.inputTokens===14&&error.researchUsage.queryCount===1);
});
