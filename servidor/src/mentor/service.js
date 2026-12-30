import {researchTopic} from './research.js';
import {mentorFocus} from './catalog.js';
import {isSystemWorkspaceKey} from '../business/system-workspace.js';
import {splitHeldActions,CONFIRM_BUTTON_PREFIX} from './action-guard.js';
import {parseRole,isPositioning,rolePrefix} from './role-scope.js';
import {featureRecords} from './features-context.js';
export const MAX_QUESTION_CHARS=12000;
export const createMentorService=({db,storage,budget,context,provider,dailyRollover})=>({
 async ask(owner,args,extras=async()=>[],executeActions=async()=>[],onPartialAnswer=null){
  // O app prefixa o prompt do papel (especialista/infra, até ~8 KB) à pergunta do usuário, que ele mesmo limita a 3.000 caracteres.
  if(typeof args.question!=='string'||!args.question.trim()||args.question.length>MAX_QUESTION_CHARS)throw Object.assign(new Error('Escreva uma pergunta de até 3.000 caracteres.'),{statusCode:400});
  if(dailyRollover?.run)await dailyRollover.run(owner);
  const session=await storage.session(owner,args.sessionId),question=args.question.trim();
  const focus=mentorFocus.includes(args.focus)?args.focus:(mentorFocus.includes(session.focus)?session.focus:'geral');
  const attachments=Array.isArray(args.attachments)?args.attachments.filter(a=>a&&typeof a.data==='string'&&typeof a.mimeType==='string').slice(0,3):[];
  const topic=researchTopic(args.researchTopic);
  const reservation=await budget.reserve(owner,session.id,args.requestId,Boolean(topic));
  if(reservation.existing){
   const existing=(await db.query("SELECT body,sources,coverage,research FROM tri_mentor_messages WHERE request_id=$1 AND owner_email=$2 AND role='assistant'",[args.requestId,owner])).rows[0];
   if(existing)return {answer:existing.body,sources:existing.sources,coverage:existing.coverage,research:existing.research,reused:true};
   throw Object.assign(new Error('Essa pergunta já foi recebida. Atualize a conversa para conferir o resultado; ela não será enviada novamente automaticamente.'),{statusCode:409});
  }
  try{
   await db.query("INSERT INTO tri_mentor_messages(session_id,owner_email,request_id,role,body,research) VALUES($1,$2,$3,'user',$4,$5)",[session.id,owner,args.requestId,question,topic?JSON.stringify({topic}):null]);
   // Últimas 30 mensagens. O Jarvis Supremo vê a conta toda; um especialista vê só as conversas do próprio papel,
   // para o assunto de outro Jarvis (ex.: uma infra) não puxar a resposta.
   const {role}=parseRole(question);
   // O assistente de uma infra já se chamou "Jarvis · <infra>": a função entre parênteses (o setor) liga as conversas antigas.
   const setor=role?question.split('\n')[0].match(/\(Infraestrutura de IA · .+\)\]$/)?.[0]:null;
   const antigo=setor?" OR (starts_with(body,'[PAPEL ATIVO: Jarvis · ') AND strpos(split_part(body,chr(10),1),$4)>0)":'';
   const sameRole=role?` AND request_id IN (SELECT request_id FROM tri_mentor_messages WHERE owner_email=$1 AND role='user' AND (starts_with(body,$3)${antigo}))`:'';
   const history=(await db.query(`SELECT role,body FROM tri_mentor_messages WHERE owner_email=$1 AND request_id<>$2 AND (role='assistant' OR request_id IN (SELECT id FROM tri_mentor_requests WHERE status='success'))${sameRole} ORDER BY id DESC LIMIT 30`,role?[owner,args.requestId,rolePrefix(role),...(setor?[setor]:[])]:[owner,args.requestId])).rows.reverse()
    // Só o que o usuário escreveu: repetir o prompt do papel gastava o corte e a pergunta se perdia.
    .map(row=>({...row,body:(row.role==='user'?parseRole(row.body).question:row.body).slice(0,6000)}));
   const infraKey=isSystemWorkspaceKey(args.infraKey)?args.infraKey:null;
  // Posicionamento e infra travada não levam o resumo financeiro nem o pulso das plataformas.
   const prepared=await context(owner,question,focus,infraKey?featureRecords(infraKey,args.features):isPositioning(role)?[]:await extras(focus),{infraKey});
   const result=await provider.answer({question,history,context:prepared,researchTopic:topic,deepMode:Boolean(args.deepMode),attachments,onPartialAnswer});
   // Trava de segurança: ações de dinheiro/cliente/bloqueio/exclusão só executam com confirmação explícita do usuário nesta mensagem.
   // Lê só a frase do usuário: com o envelope do papel ou do mercado, nenhuma confirmação seria reconhecida.
   const typed=parseRole(question).question.replace(/^MERCADO_ID:[^\n]*\n/,'');
   const {allowed,held}=splitHeldActions(typed,result.actions);
   if(held.length){
    result.actions=allowed;
    // O aviso vem antes do texto do modelo, que pode soar como se já tivesse gravado.
    result.answer=`🔒 Ainda não executei ${held.length} ação(ões) sensível(is) (${[...new Set(held.map(a=>a.type))].join(', ')}): falta sua confirmação. Use o botão abaixo para autorizar.\n\n${result.answer}`;
    result.suggestions=[...(result.suggestions||[]),{label:'✅ Confirmar e executar',prompt:`${CONFIRM_BUTTON_PREFIX} as ações que você deixou pendentes: ${held.map(a=>a.type).join(', ')}.`}].slice(0,4);
   }
   if(result.fallbackFrom)result.answer+=`\n\nℹ️ Respondi com o modelo ${result.model} porque ${result.fallbackFrom} não estava disponível.`;
   if(result.cachedTokens)console.log('[mentor] cache implícito do Gemini',{requestId:args.requestId,model:result.model,cachedTokens:result.cachedTokens,inputTokens:result.inputTokens});
   const results=result.actions?.length?await executeActions(result.actions,{infraKey}):[];
   const executed=results.filter(act=>!act.failed),failedActions=results.filter(act=>act.failed);
   // Mostra o texto exato que foi gravado: um erro de digitação do modelo aparece na hora.
   for(const act of executed.filter(act=>act.texto))result.answer+=`\n\n${act.label}\n"${act.texto}"`;
   if(failedActions.length)result.answer+=`\n\n${failedActions.map(act=>act.label).join('\n')}\nO que falhou não foi salvo; tente de novo ou faça manualmente.`;
   const sources=prepared.records.filter(row=>result.sourceIds.includes(row.id)).map(({id,source,label,route,data})=>({id,source,label,route,title:String(data?.titulo||data?.name||data?.nome||'').slice(0,120)}));
   sources.push(...(result.research?.sources||[]).filter(row=>result.sourceIds.includes(row.id)).map(row=>({id:row.id,source:'web:google',label:row.title,route:row.url})));
   for(let i=0;i<(result.suggestions||[]).length;i++){
    const sug=result.suggestions[i];
    sources.push({id:`SUG${i+1}`,source:'suggestion:prompt',label:String(sug.label).slice(0,120),route:String(sug.prompt).slice(0,1500),title:String(sug.prompt).slice(0,1500)});
   }
   for(let i=0;i<executed.length;i++){
    const act=executed[i];
    sources.unshift({id:`A${i+1}`,source:`action:${act.type}`,label:act.label,route:act.route,title:act.title||''});
   }
   const client=await db.connect();
   try{
    await client.query('BEGIN');
    await client.query("INSERT INTO tri_mentor_messages(session_id,owner_email,request_id,role,body,sources,coverage,research) VALUES($1,$2,$3,'assistant',$4,$5,$6,$7)",[session.id,owner,args.requestId,result.answer,JSON.stringify(sources),JSON.stringify(prepared.coverage),result.research?JSON.stringify(result.research):null]);
    await client.query("UPDATE tri_mentor_requests SET status='success',model=$2,input_tokens=$3,output_tokens=$4,search_queries=$5,completed_at=now() WHERE id=$1",[args.requestId,result.model,result.inputTokens,result.outputTokens,result.research?.queryCount||0]);
    await client.query('UPDATE tri_mentor_sessions SET updated_at=now() WHERE id=$1 AND owner_email=$2',[session.id,owner]);
    await client.query('COMMIT');
   }catch(error){await client.query('ROLLBACK');throw error;}finally{client.release();}
   return {answer:result.answer,sources,actions:executed,coverage:prepared.coverage,partial:prepared.partial,model:result.model,research:result.research};
  }catch(error){
   const code=Number(error.status||error.httpStatus||0);
   console.error('[mentor] falha ao responder',{requestId:args.requestId,sessionId:session.id,focus,code,name:error.name,message:String(error.message||error).slice(0,500),cause:String(error.cause?.message||'').slice(0,300),stack:String(error.stack||'').split('\n').slice(0,6).join(' | ')});
   await db.query("UPDATE tri_mentor_requests SET status=$2,input_tokens=$3,output_tokens=$4,search_queries=$5,completed_at=now() WHERE id=$1 AND status='pending'",[args.requestId,[400,401,403,404,429].includes(code)?'failed':'uncertain',error.researchUsage?.inputTokens||0,error.researchUsage?.outputTokens||0,error.researchUsage?.queryCount||0]);
   const text=String(error.message||'').toLowerCase();
   let kind='unknown',message='Não foi possível concluir a resposta. Confira a conversa antes de fazer uma nova tentativa.';
   if(code===429){kind='quota';message='A cota do Gemini foi atingida. Aguarde e confira o painel de uso.';}
   else if(error.mentorCode==='incomplete'){kind='incomplete';message='A resposta veio cortada pelo modelo. Tente de novo ou use uma pergunta mais curta.';}
   else if(/timeout|timed out|abort|deadline|etimedout|econnreset|fetch failed/.test(text)||code===504||code===408){kind='timeout';message='O Gemini demorou demais para responder. Tente novamente em instantes.';}
   else if([500,502,503].includes(code)){kind='provider';message='O Gemini está instável no momento. Tente novamente em instantes.';}
   else if(code===401||code===403){kind='auth';message='A chave do Gemini foi recusada. Verifique a configuração do servidor.';}
   throw Object.assign(new Error(message),{statusCode:code===429?429:503,kind,retryable:['timeout','provider','incomplete','unknown'].includes(kind)});
  }
 },
});
