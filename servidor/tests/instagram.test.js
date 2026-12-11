import test from 'node:test';
import assert from 'node:assert/strict';
import {createHmac,randomBytes} from 'node:crypto';
import {instagramConfig,sealToken,openToken,validSignature,instagramAddress,instagramRecipient} from '../src/communications/instagram/config.js';
import {instagramChunks} from '../src/communications/instagram/delivery.js';
import {createInstagramApi} from '../src/communications/instagram/api.js';

test('Instagram exige configuração real, cifra tokens e rejeita adulteração',()=>{
  assert.equal(instagramConfig({}).ready,false);
  const key=randomBytes(32).toString('base64'),cipher=sealToken('fictitious-access-token',key);
  assert.equal(cipher.includes('fictitious-access-token'),false);assert.equal(openToken(cipher,key),'fictitious-access-token');
  assert.throws(()=>openToken(cipher,randomBytes(32).toString('base64')));
  const raw=Buffer.from('{"object":"instagram"}'),signature='sha256='+createHmac('sha256','fixture-secret').update(raw).digest('hex');
  assert.equal(validSignature(raw,signature,'fixture-secret'),true);assert.equal(validSignature(Buffer.from('{}'),signature,'fixture-secret'),false);assert.equal(validSignature(raw,'sha256=bad','fixture-secret'),false);
});
test('Instagram não confunde IDs sociais com telefone nem mistura conta e destinatário',()=>{
  const address=instagramAddress('17841400001','19000000001');assert.equal(instagramRecipient(address,'17841400001'),'19000000001');
  assert.throws(()=>instagramRecipient(address,'17841400002'));assert.throws(()=>instagramRecipient('5588999991234@s.whatsapp.net','17841400001'));assert.throws(()=>instagramAddress('1','../../x'));
  const text='Olá! 🥊 '.repeat(300),chunks=instagramChunks(text);assert.equal(chunks.join(''),text);assert.ok(chunks.every(part=>Buffer.byteLength(part,'utf8')<=900));
});
test('API usa endpoints oficiais e não expõe credenciais em erros',async()=>{
  const calls=[],api=createInstagramApi(async(url,options)=>{calls.push({url:String(url),options});return {ok:true,json:async()=>({message_id:'fixture-mid'})};},()=>({version:'v25.0'}));
  await api.send('fixture-token','123','456',{text:'Olá'});
  assert.equal(calls[0].url,'https://graph.instagram.com/v25.0/123/messages');assert.equal(calls[0].options.headers.Authorization,'Bearer fixture-token');
  const broken=createInstagramApi(async()=>({ok:false,status:401,json:async()=>({error:{code:190,message:'secret fixture-token'}})}),()=>({version:'v25.0'}));
  await assert.rejects(broken.send('fixture-token','123','456',{text:'Teste'}),error=>!error.message.includes('fixture-token')&&error.providerCode===190);
});

test('botões Evolution não criam título vazio nem Markdown',async()=>{
  const {patchButtonHeading}=await import('../infra/evolution/patch-button-heading.mjs');
  const original='let c="*"+e.title+"*";return e?.description&&(c+=`\n\n`,c+=e.description,c+=`\n`),c';
  const patched=patchButtonHeading(original);assert.equal(patchButtonHeading(patched),patched);
  const render=new Function('e',patched);
  assert.equal(render({title:'',description:'Olá *aluno*'}),'Olá aluno\n');
  assert.equal(render({title:'Pix',description:'Código'}),'Pix\n\nCódigo\n');
  assert.throws(()=>patchButtonHeading('versão desconhecida'),/Unexpected/);
});
