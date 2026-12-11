import {businessError,businessId} from './catalog.js';
import {cleanCommercial} from './commercial.js';
import {JOURNEY_STAGES,text,option,optionalId,resultValues,financeValues,financeSummary} from './growth-validation.js';

export const createGrowthService=pool=>{
  const rows=async(sql,args=[],db=pool)=>(await db.query(sql,args)).rows||[];
  const transaction=async fn=>{
    const db=typeof pool.totalCount==='number'?await pool.connect():pool;
    try{await db.query('BEGIN');const result=await fn(db);await db.query('COMMIT');return result;}
    catch(error){await db.query('ROLLBACK');if(error.code==='23505')throw businessError('Registro duplicado; revise o período, nome ou referência.',409);throw error;}
    finally{if(db!==pool)db.release();}
  };
  const requireRecord=async(table,id,owner,db=pool)=>{
    const found=await rows(`SELECT * FROM ${table} WHERE id=$1 AND owner_email=$2 FOR UPDATE`,[businessId(id),owner],db);
    if(!found.length)throw businessError('Registro indisponível nesta conta.',404);
    return found[0];
  };
  const write=async(table,owner,args,values,db)=>{
    const fields=Object.keys(values),params=Object.values(values);
    const found=args.id
      ?await rows(`UPDATE ${table} SET ${fields.map((field,index)=>`${field}=$${index+1}`).join(',')},updated_at=NOW() WHERE id=$${fields.length+1} AND owner_email=$${fields.length+2} RETURNING id`,[...params,businessId(args.id),owner],db)
      :await rows(`INSERT INTO ${table}(${fields.join(',')},owner_email) VALUES(${[...params,owner].map((_,index)=>`$${index+1}`).join(',')}) RETURNING id`,[...params,owner],db);
    if(!found.length)throw businessError('Registro não encontrado.',404);
    return found[0];
  };
  const growthList=async owner=>{
    const tables=['clients','journeys','proposals','results','finance'];
    const fetched=await Promise.all(tables.map(table=>rows(`SELECT * FROM aln_business_${table} WHERE owner_email=$1 ORDER BY created_at DESC`,[owner])));
    const data=Object.fromEntries(tables.map((table,index)=>[table,fetched[index]]));
    data.finance=data.finance.map(row=>({...row,amount:Number(row.amount),occurred_on:row.occurred_on instanceof Date?row.occurred_on.toISOString().slice(0,10):String(row.occurred_on).slice(0,10)}));
    data.results=data.results.map(row=>{
      const baseline=Number(row.baseline),observed=Number(row.observed),delta=observed-baseline;
      const proposal=data.proposals.find(p=>p.id===row.proposal_id && p.status==='aceita');
      return {...row,period:row.period instanceof Date?row.period.toISOString().slice(0,10):String(row.period).slice(0,10),baseline,observed,target:row.target===null?null:Number(row.target),eligible_result:row.eligible_result===null?null:Number(row.eligible_result),delta,change_percent:baseline===0?null:delta/Math.abs(baseline)*100,improvement:row.direction==='reduzir'?-delta:delta,fee_estimate:row.status==='validado' && proposal && row.eligible_result!==null?Math.round(Number(row.eligible_result)*Number(proposal.terms.fee_percent))/100:null};
    });
    data.financial_periods=financeSummary(data.finance);
    data.system_links=await rows('SELECT * FROM aln_business_system_infrastructures WHERE owner_email=$1',[owner]);
    data.audit=await rows('SELECT id,entity,record_id,operation,created_at FROM aln_business_growth_audit WHERE owner_email=$1 ORDER BY id DESC LIMIT 50',[owner]);
    return data;
  };
  const saveClient=(owner,args)=>transaction(async db=>{
    const value={name:text(args.name,160,true),contact:text(args.contact),notes:text(args.notes),status:option(args.status||'prospect',['prospect','ativo','inativo'])};
    const result=await write('aln_business_clients',owner,args,value,db);
    await db.query('UPDATE aln_business_infrastructures i SET client=$1 FROM aln_business_journeys j WHERE j.infrastructure_id=i.id AND j.owner_email=i.owner_email AND j.client_id=$2 AND j.owner_email=$3',[value.name,result.id,owner]);
    return result;
  });
  const saveJourney=(owner,args)=>transaction(async db=>{
    const infra=await requireRecord('aln_business_infrastructures',args.infrastructure_id,owner,db);
    const previous=(await rows('SELECT * FROM aln_business_journeys WHERE infrastructure_id=$1 AND owner_email=$2 FOR UPDATE',[infra.id,owner],db))[0];
    const value={infrastructure_id:infra.id,client_id:optionalId(args.client_id),strategy_id:optionalId(args.strategy_id),offer_id:optionalId(args.offer_id),stage:option(args.stage,JOURNEY_STAGES),bottleneck:text(args.bottleneck),goal:text(args.goal),responsible:text(args.responsible,160),delivery_plan:text(args.delivery_plan),delivery_evidence:text(args.delivery_evidence),execution_mode:option(args.execution_mode||'planejamento',['planejamento','regras','ia','hibrido'])};
    for(const [field,table] of [['client_id','clients'],['strategy_id','strategies'],['offer_id','offers']])if(value[field])await requireRecord(`aln_business_${table}`,value[field],owner,db);
    if(value.offer_id&&value.strategy_id){const offer=await requireRecord('aln_business_offers',value.offer_id,owner,db);if(offer.strategy_id&&offer.strategy_id!==value.strategy_id)throw businessError('A oferta pertence a outro mapa estratégico.');}
    if(value.stage!=='diagnostico'&&value.stage!=='pausada'&&(!value.client_id||!value.bottleneck||!value.goal))throw businessError('Vincule cliente e defina gargalo e meta antes de avançar.');
    const proposals=await rows('SELECT id,client_id,status FROM aln_business_proposals WHERE infrastructure_id=$1 AND owner_email=$2',[infra.id,owner],db);
    if(proposals.length&&previous?.client_id!==value.client_id)throw businessError('Uma jornada com propostas não pode trocar de cliente. Crie outra infraestrutura.');
    if(value.stage==='proposta'&&!proposals.length)throw businessError('Registre a proposta antes de avançar.');
    if(['contratacao','implantacao','operacao','resultado','expansao'].includes(value.stage)&&!proposals.some(p=>p.status==='aceita'))throw businessError('Registre o aceite da proposta antes de avançar.');
    if(['operacao','resultado','expansao'].includes(value.stage)&&(!value.delivery_evidence||!value.responsible||value.execution_mode==='planejamento'))throw businessError('Registre responsável, evidência de implantação e modo de execução.');
    if(['resultado','expansao'].includes(value.stage)&&!(await rows("SELECT id FROM aln_business_results WHERE infrastructure_id=$1 AND owner_email=$2 AND status='validado' LIMIT 1",[infra.id,owner],db)).length)throw businessError('Valide um resultado antes de avançar para resultado ou expansão.');
    const result=await write('aln_business_journeys',owner,{id:previous?.id},value,db);
    if(value.client_id){const client=await requireRecord('aln_business_clients',value.client_id,owner,db);await db.query('UPDATE aln_business_infrastructures SET client=$1,updated_at=NOW() WHERE id=$2 AND owner_email=$3',[client.name,infra.id,owner]);}
    return result;
  });
  const createProposal=(owner,args)=>transaction(async db=>{
    const infra=await requireRecord('aln_business_infrastructures',args.infrastructure_id,owner,db);
    const journey=(await rows('SELECT * FROM aln_business_journeys WHERE infrastructure_id=$1 AND owner_email=$2',[infra.id,owner],db))[0];
    if(!journey?.client_id)throw businessError('Vincule a infraestrutura a um cliente antes de criar a proposta.');
    const terms=cleanCommercial(args.terms??infra.commercial);
    if(!terms.growth_goal||!terms.scope)throw businessError('Defina objetivo de crescimento e escopo na proposta.');
    const revision=Number((await rows('SELECT coalesce(max(revision),0)+1 AS revision FROM aln_business_proposals WHERE infrastructure_id=$1 AND owner_email=$2',[infra.id,owner],db))[0].revision);
    return (await rows('INSERT INTO aln_business_proposals(owner_email,infrastructure_id,client_id,offer_id,revision,title,terms) VALUES($1,$2,$3,$4,$5,$6,$7::jsonb) RETURNING id',[owner,infra.id,journey.client_id,journey.offer_id,revision,text(args.title,160,true),JSON.stringify(terms)],db))[0];
  });
  const acceptProposal=(owner,args)=>transaction(async db=>{
    const proposal=await requireRecord('aln_business_proposals',args.id,owner,db);
    if(proposal.status==='aceita')return {id:proposal.id};
    const evidence=text(args.evidence,4000,true);
    await db.query("UPDATE aln_business_proposals SET status='aceita',acceptance_evidence=$1,accepted_at=NOW() WHERE id=$2 AND owner_email=$3",[evidence,proposal.id,owner]);
    return {id:proposal.id};
  });
  const saveResult=(owner,args)=>transaction(async db=>{
    await requireRecord('aln_business_infrastructures',args.infrastructure_id,owner,db);
    const values=resultValues(args);
    if(values.proposal_id){
      const proposal=await requireRecord('aln_business_proposals',values.proposal_id,owner,db);
      if(proposal.infrastructure_id!==args.infrastructure_id||proposal.status!=='aceita')throw businessError('Use uma proposta aceita desta infraestrutura.');
      if(values.eligible_result!==null&&(!(Number(proposal.terms.fee_percent)>0)||values.metric.toLowerCase()!==proposal.terms.metric.trim().toLowerCase()))throw businessError('A métrica deve corresponder ao fee contratado nesta proposta.');
    }
    if(args.id){const previous=await requireRecord('aln_business_results',args.id,owner,db);if(previous.infrastructure_id!==args.infrastructure_id)throw businessError('Resultado pertence a outra infraestrutura.');}
    return write('aln_business_results',owner,args,{infrastructure_id:args.infrastructure_id,...values},db);
  });
  const saveFinance=(owner,args)=>transaction(async db=>{
    await requireRecord('aln_business_infrastructures',args.infrastructure_id,owner,db);
    if(args.id){const previous=await requireRecord('aln_business_finance',args.id,owner,db);if(previous.infrastructure_id!==args.infrastructure_id)throw businessError('Lançamento pertence a outra infraestrutura.');}
    return write('aln_business_finance',owner,args,{infrastructure_id:args.infrastructure_id,...financeValues(args)},db);
  });
  const linkSystem=(owner,args)=>transaction(async db=>{
    await requireRecord('aln_business_infrastructures',args.infrastructure_id,owner,db);
    await requireRecord('aln_business_systems',args.system_id,owner,db);
    if(args.unlink!==undefined&&typeof args.unlink!=='boolean')throw businessError('Opção de vínculo inválida.');
    if(args.unlink)await db.query('DELETE FROM aln_business_system_infrastructures WHERE owner_email=$1 AND infrastructure_id=$2 AND system_id=$3',[owner,args.infrastructure_id,args.system_id]);
    else await db.query('INSERT INTO aln_business_system_infrastructures(owner_email,infrastructure_id,system_id) VALUES($1,$2,$3) ON CONFLICT DO NOTHING',[owner,args.infrastructure_id,args.system_id]);
    await db.query('INSERT INTO aln_business_growth_audit(owner_email,entity,record_id,operation,after_data) VALUES($1,$2,$3,$4,$5::jsonb)',[owner,'system_links',args.infrastructure_id,args.unlink?'UNLINK':'LINK',JSON.stringify({system_id:args.system_id})]);
    return {ok:true};
  });
  return {growthList,saveClient,saveJourney,createProposal,acceptProposal,saveResult,saveFinance,linkSystem};
};
