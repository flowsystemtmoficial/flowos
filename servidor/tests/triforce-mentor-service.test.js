import test from 'node:test';
import assert from 'node:assert/strict';
import {createMentorService,MAX_QUESTION_CHARS} from '../src/mentor/service.js';

const stop=new Error('validação passou');
const service=createMentorService({db:{},storage:{session:async()=>{throw stop;}},budget:{},context:async()=>({}),provider:{}});

test('pergunta com o prompt do papel (acima de 3.000 caracteres) passa na validação',async()=>{
 await assert.rejects(service.ask('a@b.c',{question:'x'.repeat(5000)}),err=>err===stop);
});

test('pergunta vazia ou gigante é recusada com 400',async()=>{
 await assert.rejects(service.ask('a@b.c',{question:'   '}),err=>err.statusCode===400);
 await assert.rejects(service.ask('a@b.c',{question:'x'.repeat(MAX_QUESTION_CHARS+1)}),err=>err.statusCode===400);
});

// Perguntas como o app as envia: com o envelope do especialista e/ou do mercado.
const askAndCollect=async question=>{
 const executed=[];
 const service=createMentorService({
  db:{query:async()=>({rows:[]}),connect:async()=>({query:async()=>({rows:[]}),release:()=>{}})},
  storage:{session:async()=>({id:'s',focus:'business'})},
  budget:{reserve:async()=>({})},
  context:async()=>({records:[],coverage:[]}),
  provider:{answer:async()=>({answer:'ok',sourceIds:[],actions:[{type:'infra_salvar_oferta',payload:{}}]})},
 });
 const result=await service.ask('a@b.c',{question,requestId:'r'},undefined,async actions=>{executed.push(...actions);return [];});
 return {executed,answer:result.answer};
};
const wrap=text=>`[PAPEL ATIVO: Jarvis · ImobGrowth (Infraestrutura de IA)]\nAtue como Head de Produto. Não invente dados?\n\nSOLICITAÇÃO:\n${text}`;

test('confirmação dentro do envelope do papel ou do mercado libera a ação sensível',async()=>{
 const button='Confirmo. Execute agora as ações que você deixou pendentes: infra_salvar_oferta.';
 for(const q of [wrap(button),wrap('Sim! Pode gravar.'),wrap('MERCADO_ID:abc\nsim'),'MERCADO_ID:abc\nsim'])assert.equal((await askAndCollect(q)).executed.length,1,q);
});

test('pergunta dentro do envelope continua retida e o aviso abre a resposta',async()=>{
 const {executed,answer}=await askAndCollect(wrap('Devo salvar a oferta?'));
 assert.equal(executed.length,0);
 assert.match(answer,/^🔒 Ainda não executei/);
});
