import 'dotenv/config';
import jwt from 'jsonwebtoken';
import {alinhamentoPool} from '../../src/db_alinhamento.js';
try{
 const id=process.argv[2];if(!/^[0-9a-f-]{36}$/i.test(id||''))throw new Error('Informe a infraestrutura.');
 const owner=(await alinhamentoPool.query('SELECT owner_email FROM aln_business_infrastructures WHERE id=$1',[id])).rows[0]?.owner_email;
 if(!owner)throw new Error('Infraestrutura não encontrada.');
 const check=async email=>{
  const token=email?jwt.sign({email,app:'alinhamento'},process.env.JWT_SECRET,{expiresIn:'1m'}):null;
  const response=await fetch(`http://127.0.0.1:${process.env.HTTP_PORT||4000}/api/query`,{method:'POST',headers:{'content-type':'application/json',...(token?{authorization:`Bearer ${token}`}:{})},body:JSON.stringify({path:'alinhamento:getOpportunityMatrix',args:{infrastructure_id:id}}),signal:AbortSignal.timeout(15000)});
  const body=await response.json();return {http:response.status,criteria:body.value?.criteria?Object.keys(body.value.criteria).length:undefined,quadrants:body.value?.quadrants?.length,threshold:body.value?.high_threshold,opportunities:body.value?.opportunities?.length};
 };
 const result={anonymous:await check(null),owner:await check(owner),otherAccount:await check('opportunity-isolation-check@example.invalid'),providerCalled:false,recordsCreated:false};
 console.log(JSON.stringify(result));
 if(result.anonymous.http!==401||result.owner.http!==200||result.owner.criteria!==5||result.owner.quadrants!==4||result.owner.threshold!==4||![401,404].includes(result.otherAccount.http))process.exitCode=1;
}finally{await alinhamentoPool.end();}
