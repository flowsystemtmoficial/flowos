const TEXT_FIELDS = ['growth_goal','scope','metric','baseline','fee_basis','measurement','settlement_period','pricing_model'];
export const cleanCommercial = (input = {}) => {
  const fail = message => {throw Object.assign(new Error(message),{statusCode:400});};
  if (!input || typeof input !== 'object' || Array.isArray(input)) fail('Estrutura comercial deve ser um objeto.');
  const allowed = ['version','setup','monthly','fee_percent',...TEXT_FIELDS];
  if(Object.keys(input).some(key=>!allowed.includes(key))) fail('Campo comercial inválido.');
  if(input.version!==undefined && input.version!==1) fail('Versão comercial inválida.');
  const result={version:1};
  for(const field of ['setup','monthly','fee_percent']) {
    const value=input[field]??0;
    if(typeof value!=='number' || !Number.isFinite(value) || value<0 || (field==='fee_percent'?value>100:value>1e9))fail(`Valor comercial ${field} inválido.`);
    if(Math.abs(value*100-Math.round(value*100))>0.00001)fail(`Valor comercial ${field} deve ter até duas casas decimais.`);
    result[field]=value;
  }
  for(const field of TEXT_FIELDS) {
    const value=input[field]??'';
    if(typeof value!=='string' || value.length>4000)fail(`Campo comercial ${field} inválido.`);
    result[field]=value.trim();
  }
  if(result.fee_percent>0 && ['metric','baseline','fee_basis','measurement','settlement_period'].some(field=>!result[field]))fail('Defina métrica, linha de base, base do fee, método de medição e período de apuração.');
  return result;
};
