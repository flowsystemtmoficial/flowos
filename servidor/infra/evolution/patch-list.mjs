import { readFileSync, writeFileSync } from 'node:fs';

const file='/evolution/dist/main.js';
const source=readFileSync(file,'utf8');
const incorrect='sections:e.sections,listType:2';
const correct='sections:e.sections,listType:1';
if (source.includes(correct) && !source.includes(incorrect)) {
  console.log('Single-select list patch already applied');
} else {
  if (source.split(incorrect).length!==2) throw new Error('Unexpected Evolution list implementation');
  writeFileSync(file,source.replace(incorrect,correct));
  console.log('Evolution lists now use SINGLE_SELECT instead of PRODUCT_LIST');
}
