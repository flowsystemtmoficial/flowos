import http from 'node:http';
import jwt from 'jsonwebtoken';

export async function fitflowInternalMutation(admin,path,args) {
  if(!process.env.JWT_SECRET)throw new Error('Autenticação interna não configurada.');
  const port=Number(process.env.HTTP_PORT||4000);
  if(!Number.isInteger(port) || port<1 || port>65535)throw new Error('Porta da API interna inválida.');
  const token=jwt.sign({email:admin.email},process.env.JWT_SECRET,{expiresIn:'60s'});
  const body=JSON.stringify({path,args,format:'json'});
  return new Promise((resolve,reject)=>{
    const req=http.request({hostname:'127.0.0.1',port,path:'/api/mutation',method:'POST',headers:{Host:'api.fgaos.com.br','Content-Type':'application/json','Content-Length':Buffer.byteLength(body),Authorization:`Bearer ${token}`,'X-App-Flavor':'fitflow'}},res=>{
      const chunks=[];let size=0;
      res.on('data',chunk=>{size+=chunk.length;if(size>1048576){res.destroy(new Error('Resposta interna inválida.'));return;}chunks.push(chunk);});
      res.on('error',reject);
      res.on('end',()=>{try{resolve({ok:res.statusCode>=200 && res.statusCode<300,result:JSON.parse(Buffer.concat(chunks).toString('utf8'))});}catch{reject(new Error('Resposta interna inválida.'));}});
    });
    req.on('error',reject);req.setTimeout(20000,()=>req.destroy(new Error('Tempo de resposta da API interna esgotado.')));
    req.end(body);
  });
}
