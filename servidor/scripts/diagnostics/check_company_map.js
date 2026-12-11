import 'dotenv/config';
import jwt from 'jsonwebtoken';
import {alinhamentoPool} from '../../src/db_alinhamento.js';
try{
 const id=process.argv[2];
 if(!/^[0-9a-f-]{36}$/i.test(id||''))throw new Error('Informe a infraestrutura para consultar.');
 const owner=(await alinhamentoPool.query('SELECT owner_email FROM aln_business_infrastructures WHERE id=$1',[id])).rows[0]?.owner_email;
 if(!owner)throw new Error('Infraestrutura não encontrada.');
 const check=async email=>{
  const token=email?jwt.sign({email,app:'alinhamento'},process.env.JWT_SECRET,{expiresIn:'1m'}):null;
  const response=await fetch(`http://127.0.0.1:${process.env.HTTP_PORT||4000}/api/query`,{method:'POST',headers:{'content-type':'application/json',...(token?{authorization:`Bearer ${token}`}:{})},body:JSON.stringify({path:'alinhamento:getCompanyMap',args:{infrastructure_id:id}}),signal:AbortSignal.timeout(15000)});
  const body=await response.json();return {http:response.status,status:body.status,areas:body.value?.areas?.length,stages:body.value?.value_stages?.length,summary:body.value?.summary};
 };
 const result={anonymous:await check(null),owner:await check(owner),otherAccount:await check('company-map-isolation-check@example.invalid'),companyRecordsCreated:false};
 console.log(JSON.stringify(result));
 if(result.anonymous.http!==401||result.owner.http!==200||result.owner.areas!==8||result.owner.stages!==6||![401,404].includes(result.otherAccount.http))process.exitCode=1;
}finally{await alinhamentoPool.end();}
