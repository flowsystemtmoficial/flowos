import {INFRA_RISKY_TYPES} from './infra-actions.js';

// Ações que mexem em dinheiro, bloqueio, exclusão ou dados de clientes: só executam com confirmação explícita.
export const RISKY_ACTION_TYPES=new Set([
 'pagar_saida','ajustar_saldo_conta','bloquear_veiculo_sentinela','excluir_fonte',
 'criar_cliente_sentinela','criar_cliente_autoflow','aportar_planejamento',
 'editar_saida','criar_saida','criar_entrada','criar_investimento','criar_planejamento',
 ...INFRA_RISKY_TYPES,
]);

// Prefixo do botão "Confirmar e executar" gerado pelo próprio servidor (mentor/service.js).
export const CONFIRM_BUTTON_PREFIX='Confirmo. Execute agora';

const NEGATION=/(^|\W)(n[aã]o|nunca|jamais|cancel\w*|desist\w*|espera\w*|pare|para)(\W|$)/i;
const AFFIRMATIVE_START=/^(sim|s|ok|confirmo|confirmado|autorizo|pode|manda ver|fa[cç]a|execute|executa|pague|bloqueie|exclua|ajuste|cadastre|crie|registre|lance)(\W|$)/i;
const MAX_CONFIRMATION_WORDS=20;

// Confirmação só vale para o botão do servidor ou para uma mensagem curta, afirmativa, sem negação e sem ser pergunta.
// Palavras soltas como "pagar" dentro de uma pergunta ("quanto devo pagar?") não confirmam nada.
export const isExplicitConfirmation=question=>{
 const text=String(question||'').trim();
 if(!text)return false;
 if(text.startsWith(CONFIRM_BUTTON_PREFIX))return true;
 if(text.includes('?'))return false;
 if(NEGATION.test(text))return false;
 if(text.split(/\s+/).length>MAX_CONFIRMATION_WORDS)return false;
 return AFFIRMATIVE_START.test(text);
};

export const splitHeldActions=(question,actions=[])=>{
 const list=Array.isArray(actions)?actions:[];
 if(isExplicitConfirmation(question))return {allowed:list,held:[]};
 const held=list.filter(a=>RISKY_ACTION_TYPES.has(a?.type));
 return {allowed:list.filter(a=>!held.includes(a)),held};
};
