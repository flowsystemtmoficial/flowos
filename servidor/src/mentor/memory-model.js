export const memoryCategories={contexto:'Contexto',regra_negocio:'Regra de negócio',decisao:'Decisão',preferencia:'Preferência',aprendizado:'Aprendizado',estrategia:'Estratégia',tecnico:'Tecnologia'};
export const memoryScopes={geral:'Geral',business:'Business',financeiro:'Financeiro',metas:'Metas',execucao:'Execução',conhecimento:'Segundo Cérebro',bemestar:'Bem-estar',revisao:'Revisão'};
export const memoryPriorities={critical:'Crítica',high:'Alta',normal:'Normal',low:'Baixa'};
export const memoryError=(message,statusCode=400)=>Object.assign(new Error(message),{statusCode});
const text=(value,max)=>{if(typeof value!=='string'||value.length>max)throw memoryError(`Informe texto de até ${max} caracteres.`);return value.trim();};
export const memoryValues=args=>{
 const title=text(args.title,160),body=text(args.body,6000);if(!title||!body)throw memoryError('Informe título e conteúdo da memória.');
 const category=args.category||'contexto',scope=args.scope||'geral',priority=args.priority||'normal';
 if(!Object.hasOwn(memoryCategories,category)||!Object.hasOwn(memoryScopes,scope)||!Object.hasOwn(memoryPriorities,priority))throw memoryError('Categoria, área ou prioridade inválida.');
 if(!Array.isArray(args.tags||[])||(args.tags||[]).length>10)throw memoryError('Use até dez etiquetas.');
 const tags=[...new Set((args.tags||[]).map(tag=>text(tag,40)).filter(Boolean))];
 for(const key of ['pinned','use_in_mentor'])if(args[key]!==undefined&&typeof args[key]!=='boolean')throw memoryError('Opção inválida.');
 return {title,body,category,scope,priority,tags,source:text(args.source||'',1000),pinned:args.pinned??false,use_in_mentor:args.use_in_mentor??true};
};
export const memoryRevision=value=>{if(!Number.isInteger(value)||value<0)throw memoryError('Reabra a memória antes de salvar.',409);return value;};
