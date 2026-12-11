import {readFileSync,writeFileSync} from 'node:fs';
import {resolve} from 'node:path';
import {fileURLToPath} from 'node:url';

export function patchButtonHeading(source) {
  const before='let c="*"+e.title+"*";return e?.description&&(c+=`\n\n`,c+=e.description,c+=`\n`),c';
  const after='let c=String(e.title||"").replace(/\\*/g,"");return e?.description&&(c+=(c?`\n\n`:""),c+=String(e.description).replace(/\\*/g,""),c+=`\n`),c';
  if(source.includes(after))return source;
  if(source.split(before).length!==2)throw new Error('Unexpected Evolution button heading implementation');
  return source.replace(before,after);
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)) {
  const file='/evolution/dist/main.js';
  writeFileSync(file,patchButtonHeading(readFileSync(file,'utf8')));
  console.log('Evolution button headings use plain text without empty header');
}
