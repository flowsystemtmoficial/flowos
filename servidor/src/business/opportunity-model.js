import {businessError,businessId} from './catalog.js';
export const opportunityCriteria={impact:'Impacto financeiro',revenue_proximity:'Proximidade com a receita',frequency:'Frequência',ai_leverage:'Alavancagem com IA',measurability:'Facilidade de mensuração'};
export const opportunityQuadrants=[{id:'q1',name:'Atacar primeiro',description:'Alto impacto financeiro e alta proximidade com a receita.'},{id:'q2',name:'Otimizar',description:'Alto impacto financeiro e baixa proximidade com a receita.'},{id:'q3',name:'Ignorar por agora',description:'Baixo impacto financeiro e baixa proximidade com a receita.'},{id:'q4',name:'Experimentar',description:'Baixo impacto financeiro e alta proximidade com a receita.'}];
export const opportunityFields={problem:2000,proposal:3000,rationale:3000,evidence:2000,financial_hypothesis:1500,action_plan:4000,responsible:160,metric:1000,baseline:1000,target:1000,effort:1000,notes:2000};
export const opportunityStates=['rascunho','avaliada','planejada','em_teste','em_execucao','concluida','adiada'];
export const opportunityRating=scores=>{
 const count=Object.keys(opportunityCriteria).filter(key=>Number.isInteger(scores?.[key])&&scores[key]>=1&&scores[key]<=5).length;
 const x=scores?.revenue_proximity,y=scores?.impact;
 const quadrant=![x,y].every(value=>Number.isInteger(value)&&value>=1&&value<=5)?null:y>=4?(x>=4?'q1':'q2'):(x>=4?'q4':'q3');
 return {quadrant,rated_criteria:count,total_score:count===5?Object.values(scores).reduce((sum,value)=>sum+value,0):null};
};
const text=(value,max)=>{
 if(value==null)return '';
 if(typeof value!=='string'||value.length>max)throw businessError(`Informe texto de até ${max} caracteres.`);
 return value.trim();
};
export const opportunityValues=args=>{
 const title=text(args.title,160);if(!title)throw businessError('Dê um nome à oportunidade.');
 for(const value of [args.scores,args.details])if(value!=null&&(typeof value!=='object'||Array.isArray(value)))throw businessError('Avaliação inválida.');
 const scores=Object.fromEntries(Object.keys(opportunityCriteria).map(key=>{
  const value=args.scores?.[key]??null;
  if(value!==null&&(!Number.isInteger(value)||value<1||value>5))throw businessError('Use notas inteiras de 1 a 5 ou deixe sem avaliar.');
  return [key,value];
 }));
 const details=Object.fromEntries(Object.entries(opportunityFields).map(([key,max])=>[key,text(args.details?.[key],max)]));
 const state=args.state||'rascunho';if(!opportunityStates.includes(state))throw businessError('Etapa da oportunidade inválida.');
 if(!['rascunho','adiada'].includes(state)&&(opportunityRating(scores).rated_criteria!==5||!details.rationale))throw businessError('Preencha as cinco notas e a justificativa para concluir a avaliação.');
 if(['planejada','em_teste','em_execucao','concluida'].includes(state)&&(!details.action_plan||!details.responsible||!details.metric))throw businessError('Informe plano de ação, responsável e indicador antes de avançar.');
 if(state==='concluida'&&!details.evidence)throw businessError('Registre a evidência da conclusão.');
 let due_date=null;
 if(args.due_date){
  const value=args.due_date;
  if(typeof value!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(value)||!Number.isFinite(Date.parse(`${value}T00:00:00Z`))||new Date(`${value}T00:00:00Z`).toISOString().slice(0,10)!==value)throw businessError('Prazo inválido. Use uma data válida.');
  due_date=value;
 }
 return {title,state,scores,details,due_date,source_process_id:args.source_process_id?businessId(args.source_process_id):null};
};
export const sourceSnapshot=process=>({id:process.id,name:process.name,area_id:process.area_id,revision:process.revision,bottleneck:process.details?.bottleneck||'',proposal:process.details?.ai_opportunity||''});
