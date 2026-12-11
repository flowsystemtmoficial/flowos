import {readFile} from 'node:fs/promises';
export const createDataSchema=db=>{
  let pending;
  return ()=>pending??=(async()=>{
    for(const name of ['triforce_business','infrastructure_data'])await db.query(await readFile(new URL(`../../../scripts/migrations/${name}.sql`,import.meta.url),'utf8'));
  })().catch(error=>{pending=null;throw error;});
};
