import {businessError,businessId} from './catalog.js';
export const JOURNEY_STAGES=['diagnostico','proposta','contratacao','implantacao','operacao','resultado','expansao','pausada'];
export const text=(value,limit=4000,required=false)=>{
  if(value!=null && typeof value!=='string')throw businessError('Texto inválido.');
  const result=(value??'').trim();
  if(result.length>limit || required&&!result)throw businessError(required?'Preencha os campos obrigatórios.':'Texto excede o limite.');
  return result;
};
export const option=(value,allowed)=>{if(!allowed.includes(value))throw businessError('Opção inválida.');return value;};
export const optionalId=value=>value?businessId(value):null;
export const number=(value,{optional=false,money=false,positive=false}={})=>{
  if(optional && (value===null || value===undefined || value===''))return null;
  if(typeof value!=='number'||!Number.isFinite(value)||Math.abs(value)>1e9||positive&&value<=0||money&&(value<0||Math.abs(value*100-Math.round(value*100))>.00001))throw businessError('Valor numérico inválido.');
  return value;
};
export const date=value=>{
  if(typeof value!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(value)||!Number.isFinite(Date.parse(value))||new Date(value).toISOString().slice(0,10)!==value)throw businessError('Data inválida; use AAAA-MM-DD.');
  return value;
};
export const resultValues=args=>{
  const value={period:date(args.period),metric:text(args.metric,160,true),unit:text(args.unit,40),baseline:number(args.baseline),observed:number(args.observed),target:number(args.target,{optional:true}),direction:option(args.direction,['aumentar','reduzir']),evidence:text(args.evidence,4000,true),status:option(args.status,['registrado','validado']),reviewer:text(args.reviewer,160),eligible_result:number(args.eligible_result,{optional:true,money:true}),attribution:text(args.attribution),proposal_id:optionalId(args.proposal_id)};
  if(value.period.slice(-2)!=='01')throw businessError('O período deve começar no primeiro dia do mês.');
  if(value.status==='validado'&&!value.reviewer)throw businessError('Informe quem validou o resultado.');
  if(value.eligible_result!==null && (value.status!=='validado'||!value.proposal_id||!value.attribution))throw businessError('Fee exige proposta aceita, resultado validado e justificativa da atribuição.');
  return value;
};
export const financeValues=args=>{
  const kind=option(args.kind,['entrada','saida']);
  return {occurred_on:date(args.occurred_on),kind,category:option(args.category,kind==='entrada'?['setup','recorrencia','fee','outros']:['implantacao','trabalho','consumo','compartilhado','ferramentas','outros']),amount:number(args.amount,{money:true,positive:true}),status:option(args.status,['previsto','realizado','cancelado']),description:text(args.description,4000,true),reference:text(args.reference,160)};
};
export const financeSummary=entries=>{
  const periods={};
  for(const entry of entries){
    if(entry.status==='cancelado')continue;
    const period=String(entry.occurred_on).slice(0,7);
    const row=periods[period]??={period,income:0,expenses:0,planned_income:0,planned_expenses:0};
    const field=entry.status==='realizado'?(entry.kind==='entrada'?'income':'expenses'):(entry.kind==='entrada'?'planned_income':'planned_expenses');
    row[field]+=Math.round(Number(entry.amount)*100);
  }
  return Object.values(periods).sort((a,b)=>b.period.localeCompare(a.period)).map(row=>({...Object.fromEntries(Object.entries(row).map(([k,v])=>[k,k==='period'?v:v/100])),cash_balance:(row.income-row.expenses)/100}));
};
