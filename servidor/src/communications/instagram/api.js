import {requireInstagram} from './config.js';
const json=async(url,options={},request=fetch)=>{
  const response=await request(url,{...options,signal:AbortSignal.timeout(15000),redirect:'error'});
  let body;try{body=await response.json();}catch{body={};}
  if(!response.ok||body.error){const error=Object.assign(new Error(`Instagram recusou a operação (${body.error?.code||response.status}).`),{httpStatus:response.status,providerCode:body.error?.code});throw error;}
  return body;
};
export const createInstagramApi=(request=fetch,settings=requireInstagram)=>{
  const graph=(token,path,params={},method='GET')=>{
    const config=settings(),url=new URL(`https://graph.instagram.com/${config.version}/${path}`);
    const options={method,headers:{Authorization:`Bearer ${token}`}};
    if(method==='GET')for(const [key,value] of Object.entries(params))url.searchParams.set(key,String(value));
    else{options.headers['Content-Type']='application/json';options.body=JSON.stringify(params);}
    return json(url,options,request);
  };
  return {
    graph,
    exchange:async code=>{
      const config=settings();
      const short=await json('https://api.instagram.com/oauth/access_token',{method:'POST',body:new URLSearchParams({client_id:config.clientId,client_secret:config.clientSecret,grant_type:'authorization_code',redirect_uri:config.redirect,code})},request);
      const data=short.data?.[0]||short;
      if(!data.access_token)throw new Error('Instagram não retornou uma autorização válida.');
      const url=new URL('https://graph.instagram.com/access_token');
      for(const [key,value] of Object.entries({grant_type:'ig_exchange_token',client_secret:config.clientSecret,access_token:data.access_token}))url.searchParams.set(key,value);
      const long=await json(url,{},request);
      if(!long.access_token||!(Number(long.expires_in)>0))throw new Error('Instagram não retornou uma autorização de longa duração.');
      return long;
    },
    profile:token=>graph(token,'me',{fields:'user_id,username'}),
    contact:(token,id)=>graph(token,id,{fields:'name,username,profile_pic'}),
    subscribe:(token,id)=>graph(token,`${id}/subscribed_apps`,{subscribed_fields:'messages,messaging_postbacks,messaging_seen'},'POST'),
    send:(token,id,recipient,message)=>graph(token,`${id}/messages`,{recipient:{id:recipient},message},'POST'),
    refresh:async token=>{
      const url=new URL('https://graph.instagram.com/refresh_access_token');url.searchParams.set('grant_type','ig_refresh_token');url.searchParams.set('access_token',token);
      return json(url,{},request);
    },
  };
};
export const instagramApi=createInstagramApi();
