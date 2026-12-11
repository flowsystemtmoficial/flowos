import {readFile} from 'node:fs/promises';
import {mentorId} from './storage.js';
import {embedText} from './embeddings.js';
import {memoryValues,memoryRevision,memoryError,memoryCategories,memoryScopes,memoryPriorities} from './memory-model.js';
const order="pinned DESC,CASE priority WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'normal' THEN 2 ELSE 3 END,updated_at DESC,id";
const publicCols='id,owner_email,title,body,category,scope,priority,tags,source,pinned,use_in_mentor,revision,created_at,updated_at';
export const createMemoryService=db=>{
 let migration;
 const ready=()=>migration??=readFile(new URL('../../scripts/migrations/triforce_memory.sql',import.meta.url),'utf8').then(sql=>db.query(sql)).catch(error=>{migration=null;throw error;});
 const list=async(owner,args={})=>{
  const search=String(args.search||'').trim().slice(0,200),category=args.category||'',scope=args.scope||'';
  const offset=args.offset??0;if(!Number.isInteger(offset)||offset<0||offset>100000)throw memoryError('Página inválida.');
  if(category&&!Object.hasOwn(memoryCategories,category)||scope&&!Object.hasOwn(memoryScopes,scope))throw memoryError('Filtro inválido.');
  const where="owner_email=$1 AND ($2='' OR title ILIKE '%'||$2||'%' OR body ILIKE '%'||$2||'%' OR array_to_string(tags,' ') ILIKE '%'||$2||'%') AND ($3='' OR category=$3) AND ($4='' OR scope=$4)";
  const params=[owner,search,category,scope];
  const rows=(await db.query(`SELECT ${publicCols} FROM tri_memory_entries WHERE ${where} ORDER BY ${order} LIMIT 50 OFFSET $5`,[...params,offset])).rows;
  const total=(await db.query(`SELECT count(*)::int AS n FROM tri_memory_entries WHERE ${where}`,params)).rows[0].n;
  return {entries:rows,total,next:offset+rows.length<total?offset+rows.length:null,categories:memoryCategories,scopes:memoryScopes,priorities:memoryPriorities};
 };
 const save=async(owner,args)=>{
  const values=memoryValues(args),revision=memoryRevision(args.revision),keys=Object.keys(values),params=Object.values(values);
  const vec=await embedText(`${values.title}\n${values.body}\n${values.tags.join(' ')}`);
  const embJson=vec?JSON.stringify(vec):null;
  if(args.id){
   const result=await db.query(`UPDATE tri_memory_entries SET ${keys.map((key,i)=>`${key}=$${i+1}`).join(',')},embedding=COALESCE($${keys.length+4},embedding),revision=revision+1,updated_at=now() WHERE id=$${keys.length+1} AND owner_email=$${keys.length+2} AND revision=$${keys.length+3} RETURNING ${publicCols}`,[...params,mentorId(args.id),owner,revision,embJson]);
   if(!result.rowCount)throw memoryError('Memória indisponível ou alterada em outra sessão. Atualize a lista e revise.',409);return result.rows[0];
  }
  if(revision!==0)throw memoryError('Revisão inválida.',409);
  return (await db.query(`INSERT INTO tri_memory_entries(${keys.join(',')},owner_email,embedding) VALUES(${[...params,owner,embJson].map((_,i)=>`$${i+1}`).join(',')}) RETURNING ${publicCols}`,[...params,owner,embJson])).rows[0];
 };
 const remove=async(owner,args)=>{
  const result=await db.query('DELETE FROM tri_memory_entries WHERE id=$1 AND owner_email=$2 AND revision=$3 RETURNING id',[mentorId(args.id),owner,memoryRevision(args.revision)]);
  if(!result.rowCount)throw memoryError('Memória indisponível ou alterada em outra sessão. Atualize a lista e revise.',409);return {success:true};
 };
 return {ready,list,save,remove};
};
