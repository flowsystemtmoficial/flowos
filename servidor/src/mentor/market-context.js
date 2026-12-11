import {sanitizeMentorData} from './catalog.js';

export const selectMarketContext=async(db,owner,question)=>{
 const id=String(question).match(/MERCADO_ID:([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})/i)?.[1];
 if(!id||!db)return [];
 const row=(await db.query('SELECT id,name,details,status,updated_at FROM aln_business_markets WHERE id=$1 AND owner_email=$2',[id,owner])).rows[0];
 if(!row)return [];
 const data=sanitizeMentorData(row);
 if(JSON.stringify(data).length>6000){
  data.details=Object.fromEntries(Object.entries(data.details||{}).map(([key,value])=>[key,String(value).slice(0,400)]));
  data.contexto_parcial=true;
 }
 return [{source:'aln_business_markets',label:'Mercado escolhido para análise',route:'/alinhamento/business',data}];
};
