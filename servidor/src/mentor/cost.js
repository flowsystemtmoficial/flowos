// Custo ESTIMADO do Mentor. Preços públicos do Gemini em USD por 1 milhão de tokens; revise quando o Google mudar a tabela.
// É uma estimativa para controle de orçamento, não a fatura: confira o valor real no painel do Google AI Studio / Cloud.
export const PRICES_USD_PER_MILLION={
 'gemini-2.5-pro':{in:1.25,out:10},
 'gemini-2.5-flash-lite':{in:0.10,out:0.40},
 'gemini-2.5-flash':{in:0.30,out:2.50},
 'gemini-2.0-flash':{in:0.10,out:0.40},
};
const LITE_PRICE={in:0.10,out:0.40};
const PRO_PRICE={in:1.25,out:10};
const DEFAULT_PRICE={in:0.30,out:2.50};
// Pesquisa com Google Search (grounding): ~US$ 35 por 1.000 consultas.
export const SEARCH_QUERY_USD=0.035;
const DEFAULT_USD_BRL=5.5;

export const priceFor=model=>{
 const name=String(model||'').toLowerCase();
 const exact=Object.keys(PRICES_USD_PER_MILLION).sort((a,b)=>b.length-a.length).find(key=>name.startsWith(key));
 if(exact)return PRICES_USD_PER_MILLION[exact];
 // Modelo novo/desconhecido: assume a faixa do mesmo tipo (lite/pro) em vez de custo zero.
 if(/lite/.test(name))return LITE_PRICE;
 if(/pro/.test(name))return PRO_PRICE;
 return DEFAULT_PRICE;
};

export const usdBrlRate=(env=process.env)=>{
 const rate=Number(env.TRIFORCE_MENTOR_USD_BRL);
 return rate>0?rate:DEFAULT_USD_BRL;
};

export const estimateCostBrl=({model,inputTokens=0,outputTokens=0,searchQueries=0},env=process.env)=>{
 const price=priceFor(model);
 const usd=(Number(inputTokens)||0)/1e6*price.in+(Number(outputTokens)||0)/1e6*price.out+(Number(searchQueries)||0)*SEARCH_QUERY_USD;
 return Math.round(usd*usdBrlRate(env)*10000)/10000;
};
