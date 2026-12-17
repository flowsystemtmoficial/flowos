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
