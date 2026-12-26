import { isSystemWorkspaceKey, SYSTEM_WORKSPACES } from './system-workspace.js';
import { businessError } from './catalog.js';

// O que é cada app de uma infra e de quem é o sistema (tela do app, cartão "Sobre o app").
// Os apps são os `products` de `SYSTEM_WORKSPACES`. Um documento por dono/infra/app.
export const ORIGENS = { proprio: 'sistema próprio', revenda: 'revendo um sistema de terceiros', configuro: 'configuro um sistema de terceiros' };
export const STATUS = {
    ideia: 'só ideia',
    construcao: 'em construção',
    piloto: 'em teste com clientes (piloto)',
    venda: 'pronto e à venda, ainda sem cliente pagante',
    operacao: 'em operação com clientes pagantes',
    pausado: 'pausado',
};
const PRECO_SITUACAO = { cobro: 'preço cobrado hoje', pretendo: 'preço que pretendo cobrar' };
const NOMES = { app: 'App', pdv: 'PDV', web: 'Web', sites: 'Sites' };

const texto = (v, max) => String(v ?? '').trim().slice(0, max);

// null = não respondido; 0 é resposta (ex.: implantação grátis).
const preco = v => (v === null || v === undefined || v === '' || !Number.isFinite(Number(v)) ? null : Math.min(1e9, Math.max(0, Math.round(Number(v) * 100) / 100)));
const reais = v => (v === null || v === undefined ? 'não definida' : `R$ ${v}`);

export const validarPerfilApp = (args = {}) => {
    const key = String(args.key || '');
    const app = String(args.app || '');
    if (!isSystemWorkspaceKey(key) || !SYSTEM_WORKSPACES[key].products.includes(app)) throw businessError('App desconhecido.', 400);
    const origem = Object.hasOwn(ORIGENS, args.origem) ? args.origem : '';
    return {
        key,
        app,
        dados: {
            descricao: texto(args.descricao, 1000),
            origem,
            fornecedor: origem === 'proprio' ? '' : texto(args.fornecedor, 120),
            status: Object.hasOwn(STATUS, args.status) ? args.status : '',
            proximoPasso: texto(args.proximoPasso, 300),
            precoSituacao: Object.hasOwn(PRECO_SITUACAO, args.precoSituacao) ? args.precoSituacao : '',
            precoImplantacao: preco(args.precoImplantacao),
            precoMensal: preco(args.precoMensal),
            publicos: (Array.isArray(args.publicos) ? args.publicos : []).map(p => texto(p, 60)).filter(Boolean).slice(0, 10),
            publicoDetalhe: texto(args.publicoDetalhe, 500),
            concorrentes: (Array.isArray(args.concorrentes) ? args.concorrentes : []).map(c => texto(c, 200)).filter(Boolean).slice(0, 10),
            diferencial: texto(args.diferencial, 500),
        },
    };
};

/** Uma linha por app das infras pedidas, para o prompt de IA. App sem resposta aparece como não respondido. */
export const resumirPerfisApps = (rows, infras) => [
    'APPS DA EMPRESA (o que é cada um e de quem é o sistema)',
    ...infras.flatMap(key => SYSTEM_WORKSPACES[key].products.map(app => {
        const d = (rows || []).find(r => r.bu_key === key && r.app === app)?.dados || {};
        const origem = ORIGENS[d.origem] ? `${ORIGENS[d.origem]}${d.fornecedor ? ` (${d.fornecedor})` : ''}` : 'origem não respondida';
        const status = `status: ${STATUS[d.status] || 'não respondido'}${d.proximoPasso ? `; falta: ${d.proximoPasso}` : ''}`;
        const valores = d.precoImplantacao == null && d.precoMensal == null
            ? 'preço: não respondido'
            : `${PRECO_SITUACAO[d.precoSituacao] || 'preço'}: implantação ${reais(d.precoImplantacao)}, mensalidade ${reais(d.precoMensal)}`;
        const alvo = [(d.publicos || []).join(', '), d.publicoDetalhe].filter(Boolean).join('. ') || 'não respondido';
        return `• ${SYSTEM_WORKSPACES[key].infraSeed.name} ${NOMES[app] || app}: ${d.descricao || 'não descrito'} — ${origem}; ${status}; ${valores}; cliente-alvo: ${alvo}; concorrentes: ${(d.concorrentes || []).join(' | ') || 'não informados'}${d.diferencial ? `; nosso diferencial: ${d.diferencial}` : ''}`;
    })),
].join('\n');

export const createAppProfileService = pool => ({
    get: async (owner, args) => {
        const { key, app } = validarPerfilApp(args);
        const row = (await pool.query('SELECT dados FROM aln_business_app_profiles WHERE owner_email=$1 AND bu_key=$2 AND app=$3', [owner, key, app])).rows[0];
        return { descricao: '', origem: '', fornecedor: '', status: '', proximoPasso: '', precoSituacao: '', precoImplantacao: null, precoMensal: null, publicos: [], publicoDetalhe: '', concorrentes: [], diferencial: '', ...(row?.dados || {}) };
    },
    list: async owner => (await pool.query('SELECT bu_key,app,dados FROM aln_business_app_profiles WHERE owner_email=$1', [owner])).rows,
    save: async (owner, args) => {
        const { key, app, dados } = validarPerfilApp(args);
        await pool.query(
            `INSERT INTO aln_business_app_profiles(owner_email,bu_key,app,dados) VALUES($1,$2,$3,$4::jsonb)
             ON CONFLICT (owner_email,bu_key,app) DO UPDATE SET dados=EXCLUDED.dados, updated_at=NOW()`,
            [owner, key, app, JSON.stringify(dados)]);
        return { success: true };
    },
});
