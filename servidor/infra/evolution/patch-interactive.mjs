import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export function patchInteractive(source) {
  if (source.includes('const fgaInteractive=')) return source;
  const changes=[
    ['t.viewOnceMessage){let u=', '(t.viewOnceMessage||t.interactiveMessage)){const fgaInteractive=t.interactiveMessage||t.viewOnceMessage?.message?.interactiveMessage;if(fgaInteractive)t={interactiveMessage:fgaInteractive};let u='],
    ['this.client.relayMessage(e,t,{messageId:r})', 'this.client.relayMessage(e,t,{messageId:u.key.id,...(fgaInteractive?{additionalNodes:[{tag:"biz",attrs:{},content:[{tag:"interactive",attrs:{type:"native_flow",v:"1"},content:[{tag:"native_flow",attrs:{v:"9",name:"mixed"},content:[]}]}]}]}:{})})'],
  ];
  for (const [from,to] of changes) {
    if (source.split(from).length!==2) throw new Error('Unexpected Evolution interactive relay implementation');
    source=source.replace(from,to);
  }
  return source;
}

if (process.argv[1] && resolve(process.argv[1])===fileURLToPath(import.meta.url)) {
  const file='/evolution/dist/main.js';
  writeFileSync(file,patchInteractive(readFileSync(file,'utf8')));
  console.log('Evolution interactive relay compatibility patch applied');
}
