import 'dotenv/config';
import jwt from 'jsonwebtoken';
import {alinhamentoPool} from '../../src/db_alinhamento.js';
try{
 const id=process.argv[2];if(!/^[a-f0-9-]{36}$/i.test(id||''))throw new Error('Informe a infraestrutura da conta.');
 const owner=(await alinhamentoPool.query('SELECT owner_email FROM aln_business_infrastructures WHERE id=$1',[id])).rows[0]?.owner_email;
 if(!owner)throw new Error('Infraestrutura não encontrada.');
 const check=async email=>{
  const token=email?jwt.sign({email,app:'alinhamento'},process.env.JWT_SECRET,{expiresIn:'1m'}):null;
  const response=await fetch(`http://127.0.0.1:${process.env.HTTP_PORT||4000}/api/query`,{method:'POST',headers:{'content-type':'application/json',...(token?{authorization:`Bearer ${token}`}:{})},body:JSON.stringify({path:'alinhamento:listBusinessMarkets',args:{}}),signal:AbortSignal.timeout(15000)});
  const data=await response.json();return {http:response.status,markets:data.value?.markets?.length,links:data.value?.links?.length,infrastructures:data.value?.infrastructures?.length};
 };
 const result={anonymous:await check(null),owner:await check(owner),otherAccount:await check('markets-isolation-check@example.invalid'),recordsCreated:false,providerCalled:false};console.log(JSON.stringify(result));
 if(result.anonymous.http!==401||result.owner.http!==200||result.otherAccount.markets!==0||result.otherAccount.links!==0||result.otherAccount.infrastructures!==0)process.exitCode=1;
}finally{await alinhamentoPool.end();}
