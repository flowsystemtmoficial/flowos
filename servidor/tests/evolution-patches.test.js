import test from 'node:test';
import assert from 'node:assert/strict';
import { patchInteractive } from '../infra/evolution/patch-interactive.mjs';

test('interactive relay removes view-once wrapper and supplies native-flow nodes',async () => {
  const source='async function send(e,t,r){if(t.viewOnceMessage){let u=generate(e,t),m=await this.client.relayMessage(e,t,{messageId:r});return m}return "regular"}';
  const patched=patchInteractive(source);
  assert.equal(patchInteractive(patched),patched);
  assert.throws(()=>patchInteractive('unknown upstream code'));
  const send=new Function('generate',`return (${patched})`)((jid,message)=>({key:{id:'generated-id'}}));
  let captured;
  const receiver={client:{relayMessage:async(jid,message,options)=>{captured={jid,message,options};return 'provider-id';}}};
  const interactiveMessage={body:{text:'Menu'},nativeFlowMessage:{buttons:[{name:'quick_reply',buttonParamsJson:'{"id":"fga:menu:1"}'}]}};
  assert.equal(await send.call(receiver,'contact', {viewOnceMessage:{message:{interactiveMessage}}}), 'provider-id');
  assert.equal(captured.message.viewOnceMessage,undefined);
  assert.deepEqual(captured.message.interactiveMessage,interactiveMessage);
  assert.equal(captured.options.messageId,'generated-id');
  const biz=captured.options.additionalNodes[0];
  assert.equal(biz.tag,'biz');
  assert.deepEqual(biz.content[0].attrs,{type:'native_flow',v:'1'});
  assert.deepEqual(biz.content[0].content[0].attrs,{v:'9',name:'mixed'});
  assert.equal(await send.call(receiver,'contact',{conversation:'Hello'}),'regular');
});
