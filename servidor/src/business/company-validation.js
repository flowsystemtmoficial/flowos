import {businessError} from './catalog.js';
import {companyAreas,valueStages,processFields,profileFields} from './company-catalog.js';
const text=(value,max)=>{
 if(value==null)return '';
 if(typeof value!=='string'||value.length>max)throw businessError(`Informe texto de até ${max} caracteres.`);
 return value.trim();
};
const fields=(data,catalog)=>{
 if(data!=null&&(typeof data!=='object'||Array.isArray(data)))throw businessError('Preenchimento inválido.');
 return Object.fromEntries(Object.entries(catalog).map(([key,max])=>[key,text(data?.[key],max)]));
};
export const mapRevision=value=>{
 if(!Number.isInteger(value)||value<0)throw businessError('Atualize o mapa antes de salvar.',409);
 return value;
};
export const companyProfileValues=args=>({profile:fields(args.profile,profileFields),value_flow:Object.fromEntries(valueStages.map(stage=>[stage.id,fields(args.value_flow?.[stage.id],{description:2000,handoff:1500,indicator:1000,bottleneck:1500})]))});
export const companyProcessValues=args=>{
 const area=companyAreas.find(row=>row.id===args.area_id);
 if(!area)throw businessError('Área inválida.');
 const standard=area.activities.find(row=>row.id===args.activity_id);
 if(!standard&&!/^custom_[0-9a-f-]{36}$/i.test(args.activity_id||''))throw businessError('Atividade inválida para esta área.');
 const name=standard?.name||text(args.name,160);
 if(!name)throw businessError('Informe o nome da atividade.');
 const applicability=args.applicability||'avaliar',maturity=args.maturity||'desconhecida',priority=args.priority||'media';
 if(!['avaliar','aplica','nao_aplica'].includes(applicability)||!['desconhecida','manual','padronizada','automatizada'].includes(maturity)||!['baixa','media','alta'].includes(priority))throw businessError('Situação do processo inválida.');
 const details=fields(args.details,processFields);
 if(applicability==='nao_aplica'&&!details.not_applicable_reason)throw businessError('Explique por que esta atividade não se aplica.');
 if(maturity==='automatizada'&&!details.evidence)throw businessError('Registre uma evidência da automação existente.');
 return {area_id:area.id,activity_id:args.activity_id,name,applicability,maturity,priority,details};
};
