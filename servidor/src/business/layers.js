import {randomUUID} from 'node:crypto';
export const BUSINESS_LAYERS=[
  {id:'dados',name:'Dados',purpose:'Base',principle:'Sem dado, a IA chuta.',items:['Histórico de leads e vendas','CRM e canais conectados','Memória do negócio','Dados do processo, não só do produto']},
  {id:'inteligencia',name:'Inteligência',purpose:'Capacidade',principle:'O modelo é commodity. O contexto é o diferencial.',items:['Agentes com papel definido','Base de conhecimento da vertical','Skills e prompts versionados','Contexto do negócio']},
  {id:'orquestracao',name:'Orquestração',purpose:'Execução',principle:'Transformar resposta em ação.',items:['Fluxos, gatilhos e filas','Integrações entre sistemas','SOPs digitais','Tratamento de erro','Handoff para o humano']},
  {id:'interface',name:'Interface',purpose:'Contato',principle:'Experiência, não tela. É onde o cliente sente a infraestrutura.',items:['WhatsApp, e-mail e telefone','CRM e painel do dono','Site, LP e formulários','Experiência do cliente']},
  {id:'governanca',name:'Governança',purpose:'Confiança',principle:'Operar e provar o resultado.',items:['KPIs e painel de resultado','Logs e rastreabilidade','Revisão humana no ponto crítico','Segurança e LGPD','Custo por execução sob controle']},
];
export const layerForKind=kind=>({dados:'dados',ia:'inteligencia',automacao:'orquestracao',atendimento:'interface',observabilidade:'governanca'}[kind]||'orquestracao');
export const LAYER_STATUSES=['pendente','definida','implantada','validada'];
export const LAYER_ITEM_STATUSES=['planejado','ativo','pausado','descontinuado'];
export const LAYER_ITEM_LIMIT=200;
// 'conteudo' guarda textos gerados (ex.: resumo automático do mercado do ImobGrowth), maiores que os demais atributos.
const LONG_TEXT_ATTRS=new Set(['conteudo']);
const LONG_ATTR_LIMIT=8000;
const fail=message=>{throw Object.assign(new Error(message),{statusCode:400});};
const isPlainObject=value=>!!value && typeof value==='object' && !Array.isArray(value);
const cleanItemAttrs=(input,layerName)=>{
  if(input===undefined || input===null)return {};
  if(!isPlainObject(input))fail(`Atributos de item da camada ${layerName} devem ser um objeto.`);
  const entries=Object.entries(input);
  if(entries.length>20)fail(`Item da camada ${layerName} aceita até 20 atributos.`);
  return Object.fromEntries(entries.map(([rawKey,rawValue])=>{
    const key=String(rawKey).trim();
    if(!key || key.length>40)fail(`Atributo de item da camada ${layerName} deve ter nome com até 40 caracteres.`);
    if(rawValue!==null && typeof rawValue==='object')fail(`Atributo ${key} da camada ${layerName} deve ser texto.`);
    const value=rawValue===undefined || rawValue===null?'':String(rawValue).trim();
    const limit=LONG_TEXT_ATTRS.has(key)?LONG_ATTR_LIMIT:1000;
    if(value.length>limit)fail(`Atributo ${key} da camada ${layerName} excede ${limit} caracteres.`);
    return [key,value];
  }));
};
// Inventário da camada: fontes de dados, agentes, prompts, fluxos, canais, KPIs etc.
export function cleanLayerItems(input,layerName='') {
  if(input===undefined || input===null)return [];
  if(!Array.isArray(input))fail(`Itens da camada ${layerName} devem ser uma lista.`);
  if(input.length>LAYER_ITEM_LIMIT)fail(`A camada ${layerName} aceita até ${LAYER_ITEM_LIMIT} itens.`);
  const seen=new Set();
  return input.map(raw=>{
    if(!isPlainObject(raw))fail(`Item da camada ${layerName} inválido.`);
    const item={id:String(raw.id??'').trim()||randomUUID(),type:String(raw.type??'').trim(),name:String(raw.name??'').trim(),
      description:String(raw.description??'').trim(),owner:String(raw.owner??'').trim(),status:String(raw.status||'planejado').trim(),
      attrs:cleanItemAttrs(raw.attrs,layerName)};
    if(item.id.length>80)fail(`Identificador de item da camada ${layerName} inválido.`);
    if(seen.has(item.id))fail(`Item duplicado na camada ${layerName}.`);
    seen.add(item.id);
    if(!item.type || item.type.length>40)fail(`Tipo do item da camada ${layerName} é obrigatório (até 40 caracteres).`);
    if(!item.name || item.name.length>160)fail(`Nome do item da camada ${layerName} é obrigatório (até 160 caracteres).`);
    if(item.description.length>2000 || item.owner.length>160)fail(`Texto do item ${item.name} excede o limite.`);
    if(!LAYER_ITEM_STATUSES.includes(item.status))fail(`Status do item ${item.name} inválido.`);
    return item;
  });
}
export function cleanInfrastructureLayers(input={}) {
  if(!input || typeof input!=='object' || Array.isArray(input))fail('As camadas devem ser um objeto.');
  if(Object.keys(input).some(key=>!BUSINESS_LAYERS.some(layer=>layer.id===key)))fail('Camada de infraestrutura inválida.');
  return Object.fromEntries(BUSINESS_LAYERS.map(layer=>{
    const raw=input[layer.id]||{};
    if(typeof raw!=='object' || Array.isArray(raw))fail(`Camada ${layer.name} inválida.`);
    const data={status:raw.status||'pendente',plan:String(raw.plan||'').trim(),owner:String(raw.owner||'').trim(),evidence:String(raw.evidence||'').trim(),items:cleanLayerItems(raw.items,layer.name)};
    if(!LAYER_STATUSES.includes(data.status))fail(`Estágio da camada ${layer.name} inválido.`);
    if(data.plan.length>4000 || data.evidence.length>4000 || data.owner.length>160)fail(`Texto da camada ${layer.name} excede o limite.`);
    if(data.status!=='pendente' && !data.plan)fail(`Defina o plano da camada ${layer.name}.`);
    if(data.status==='validada' && (!data.evidence || !data.owner))fail(`Registre responsável e evidência da camada ${layer.name} antes de validar.`);
    return [layer.id,data];
  }));
}
export function infrastructureLayerSummary(layers,connections=[],sources=[]) {
  const plans=cleanInfrastructureLayers(layers||{});
  const structure=BUSINESS_LAYERS.map(layer=>{
    const modules=connections.filter(c=>(c.layer||layerForKind(c.kind))===layer.id);
    const automatic=layer.id==='dados'?sources:[];
    const installed=automatic.some(source=>source.state==='ready');
    const plan=plans[layer.id];
    // items segue sendo o guia fixo da camada; o inventário cadastrado sai em inventory.
    return {...layer,...plan,items:layer.items,inventory:plan.items,manual_status:plan.status,status:installed&&['pendente','definida'].includes(plan.status)?'implantada':plan.status,
      automatic_modules:automatic,module_count:modules.length+automatic.length,active_count:modules.filter(c=>c.status==='ativa').length+automatic.filter(s=>s.state==='ready').length};
  });
  return {layers:structure,covered:structure.filter(l=>l.module_count>0).length,validated:structure.filter(l=>l.status==='validada').length,
    missing:structure.filter(l=>!l.module_count).map(l=>l.id)};
}
