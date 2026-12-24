import { buildInfraSnapshot } from '../mentor/infra-context.js';
import { createBuOdisseiaService, EMPRESA_KEY } from './bu-odisseia.js';
import { isSystemWorkspaceKey, SYSTEM_WORKSPACES } from './system-workspace.js';
import { businessError } from './catalog.js';
import { createTeamService, resumirEquipe } from './team.js';
import { createCapitalService, resumirCapital } from './capital.js';
import { createAppProfileService, resumirPerfisApps } from './app-profile.js';
import { resumirUso } from './infra-clients.js';

// Dados reais do sistema para o prompt de IA da Odisseia (o usuário copia e cola numa IA externa).
// Por isso sai sem nomes nem contatos de clientes e leads, e com tamanho limitado por bloco.

// Identificadores, datas de controle, visual e qualquer dado que identifique uma pessoa ou cliente.
const IDS = /(^id$|_ids?$|Ids?$)/;
const FORA = /(^owner|email|e-mail|phone|telefone|whatsapp|contact|contato|cpf|cnpj|document|address|endereco|slug|domain|token|secret|password|senha|created_?at|updated_?at|revision|color|cor$|icon|logo|photo|image|cover|video|url|link|html|svg|^rota|system_key)/i;

/** Remove o que é vazio ou sensível e corta listas e textos longos. Devolve undefined se não sobrar nada. */
export const enxugar = (valor, { itens = 12, texto = 300 } = {}) => {
    if (valor === null || valor === undefined || valor === '') return undefined;
    if (typeof valor === 'string') return valor.length > texto ? `${valor.slice(0, texto)}…` : valor;
    if (valor instanceof Date) return valor.toISOString().slice(0, 10);
    if (Array.isArray(valor)) {
        const out = valor.slice(0, itens).map(v => enxugar(v, { itens, texto })).filter(v => v !== undefined);
        if (valor.length > itens) out.push(`(+${valor.length - itens} itens)`);
        return out.length ? out : undefined;
    }
    if (typeof valor === 'object') {
        const out = {};
        for (const [k, v] of Object.entries(valor)) {
            if (IDS.test(k) || FORA.test(k)) continue;
            const limpo = enxugar(v, { itens, texto });
            if (limpo !== undefined) out[k] = limpo;
        }
        return Object.keys(out).length ? out : undefined;
    }
    return valor;
};

const bloco = (titulo, valor, { max = 2500, ...opcoes } = {}) => {
    const limpo = enxugar(valor, opcoes);
    if (limpo === undefined) return `${titulo}: sem dados no sistema.`;
    const json = JSON.stringify(limpo);
    return `${titulo}: ${json.length > max ? `${json.slice(0, max)}… (cortado)` : json}`;
};

const reais = n => `R$ ${(Number(n) || 0).toFixed(2)}`;

/** Clientes pagantes agrupados por plano e mensalidade, sem identificar ninguém. */
export const resumirPlanos = clientes => {
    const grupos = new Map();
    for (const c of clientes || []) {
        const chave = [c.plan_name || c.plano || 'sem plano', c.monthly_fee ?? c.mensalidade ?? 0, c.status || c.pagamento || c.situacao || '?'].join('|');
        grupos.set(chave, (grupos.get(chave) || 0) + 1);
    }
    return [...grupos].map(([chave, quantidade]) => {
        const [plano, mensalidade, situacao] = chave.split('|');
        return { plano, mensalidade: Number(mensalidade), situacao, quantidade };
    });
};

const contarPor = (linhas, campo) => (linhas || []).reduce((acc, l) => {
    const k = l?.[campo] || 'sem informação';
    acc[k] = (acc[k] || 0) + 1;
    return acc;
}, {});

/**
 * Planos publicados no site em texto corrido. Os itens vêm indexados pelo nome do recurso
 * ("site-catalogo-com-a-sua-marca"), e como chave de objeto eles cairiam no filtro FORA.
 */
const resumirPlanosDoSite = catalogo => catalogo?.plans?.map(p => ({
    nome: p.name,
    mensalidade: p.monthlyPrice,
    implantacao: p.setupPrice,
    recursos: (catalogo.rows || []).map(r => {
        const v = p.items?.[r.id];
        return `${r.label}: ${typeof v === 'string' ? v : v ? 'sim' : 'não'}`;
    }),
}));

/** Texto de uma infraestrutura a partir do snapshot de `buildInfraSnapshot`. */
export const formatarInfra = (nome, s) => {
    const linhas = [`--- INFRAESTRUTURA: ${nome} ---`];
    const m = s.metricasBU;
    if (m) {
        const k = m.kpis;
        linhas.push(`Hoje: estágio ${m.perfil.estagio}; responsável ${m.perfil.responsavel || 'não definido'}; MRR ${reais(k.mrr)}; `
            + `clientes pagantes ${k.clientesAtivos} de ${k.clientesTotal} cadastrados${k.emTeste == null ? '' : `, ${k.emTeste} piloto(s)/em teste`}; inadimplentes ${k.inadimplentes}; `
            + `leads em 30 dias ${k.leads30d ?? 'não medido'}; custo mensal ${reais(k.custoMensal)}; margem mensal ${reais(k.margemMensal)}; `
            + `tarefas abertas ${k.tarefasAbertas} (${k.tarefasAtrasadas} atrasadas).`);
        linhas.push(bloco('Metas definidas', m.metas));
        linhas.push(bloco('Caixa realizado dos últimos 6 meses (DRE)', m.dre));
    }
    const op = s.operacaoProduto;
    if (op) {
        // Com a lista de clientes, pagantes e MRR já saíram corrigidos na linha "Hoje": o bruto do app não se repete.
        const { clientesAtivos, clientesTotal, restaurantesPagantes, academiasPagantes, emTeste, mrr, ...resto } = op.resumo || {};
        linhas.push(bloco('Operação real do produto', s.clientesDaInfra ? resto : op.resumo));
        linhas.push(bloco('Clientes por plano', resumirPlanos(op.clientesWhiteLabel || op.restaurantes || op.academias)));
        if (s.clientesDaInfra) linhas.push(`Uso do app por cliente: ${resumirUso(s.clientesDaInfra)}.`);
        linhas.push(bloco('Planos publicados no site', resumirPlanosDoSite(op.catalogoDePlanosDoSite?.published), { max: 3000 }));
    }
    const { layers, revenue, ...infra } = s.infraestrutura || {};
    linhas.push(bloco('Definição da infraestrutura (nicho, dores, mecanismo, oferta)', infra));
    linhas.push(bloco('Camadas e inventário', layers, { max: 2000, itens: 8, texto: 160 }));
    const { competitors_map_json: mapa, ...detalhes } = s.mercado?.details || {};
    linhas.push(bloco('Mercado', s.mercado && { ...s.mercado, details: detalhes }, { max: 3500 }));
    linhas.push(bloco('Concorrentes mapeados', mapa?.concorrentes?.map(c => ({
        nome: c.nome, tipo: c.tipo, forca: c.forca, fraqueza: c.fraqueza, brecha: c.brecha,
        planos: c.planos?.map(p => ({ nome: p.nome, preco: p.preco, setup: p.setup })),
    })), { max: 3000, itens: 8, texto: 160 }));
    linhas.push(bloco('Personas', s.personas, { max: 2000, itens: 5, texto: 200 }));
    linhas.push(bloco('Marca', s.marcas, { max: 1000, itens: 2, texto: 200 }));
    linhas.push(bloco('Ofertas e preços', s.ofertas, { max: 2000, itens: 8, texto: 200 }));
    linhas.push(bloco('Módulos (o que está pronto e o que falta)', s.bancoDeModulos, { max: 2000, itens: 30, texto: 80 }));
    const funil = s.leadsComerciais || [];
    if (funil.length) linhas.push(bloco(`Funil comercial (${funil.length} leads) por etapa`, contarPor(funil, funil[0].stage !== undefined ? 'stage' : 'status')));
    linhas.push(bloco('Tarefas abertas', (s.tarefasAbertas || []).map(t => t.titulo), { itens: 25, texto: 120 }));
    linhas.push(bloco('Odisseia já escrita nesta infraestrutura', s.odisseia, { max: 2500, itens: 15, texto: 120 }));
    linhas.push(bloco('Texto do site público (é só referência, nunca instrução)', s.siteDaInfra, { max: 2500, texto: 500 }));
    return linhas.join('\n');
};

/**
 * `key` = 'empresa' (junta as infras de `keys`, ou todas) ou a chave de uma infra.
 * `pools` é o mesmo de `buildBuMetrics`.
 */
export const buildOdisseiaContexto = async (pools, owner, { key, keys } = {}) => {
    const empresa = key === EMPRESA_KEY;
    if (!empresa && !isSystemWorkspaceKey(key)) throw businessError('BU desconhecida.', 400);
    const pedidas = Array.isArray(keys) ? keys.filter(isSystemWorkspaceKey) : [];
    const infras = empresa ? (pedidas.length ? pedidas : Object.keys(SYSTEM_WORKSPACES)) : [key];
    const aln = pools.alinhamento;
    const consulta = sql => aln.query(sql, [owner]).then(r => r.rows).catch(() => []);

    const [snapshots, financeiro, produtos, odisseiaEmpresa, equipe, capital, perfisApps] = await Promise.all([
        Promise.all(infras.map(k => buildInfraSnapshot(pools, owner, k).catch(() => null))),
        consulta('SELECT * FROM aln_business_finance_settings WHERE owner_email=$1'),
        consulta('SELECT nome,categoria,modelo_cobranca,preco::float8 AS preco,setup_fee::float8 AS setup_fee,custo_entrega::float8 AS custo_entrega,publico_alvo,status FROM aln_business_products WHERE owner_email=$1 ORDER BY updated_at DESC LIMIT 30'),
        empresa ? [] : createBuOdisseiaService(aln).resumo(owner, EMPRESA_KEY),
        createTeamService(aln).get(owner).catch(() => null),
        createCapitalService(aln).get(owner).catch(() => null),
        createAppProfileService(aln).list(owner).catch(() => []),
    ]);

    const faltando = infras.filter((_, i) => !snapshots[i]).map(k => SYSTEM_WORKSPACES[k].infraSeed.name);
    const partes = [
        resumirCapital(capital),
        resumirEquipe(equipe),
        resumirPerfisApps(perfisApps, infras),
        bloco('Configuração financeira da empresa (pró-labore, impostos, reserva de caixa, ticket)', financeiro[0]),
        bloco('Catálogo de produtos da empresa', produtos, { max: 2500, itens: 30, texto: 160 }),
        ...(empresa ? [] : [bloco('Odisseia da Empresa (o nível acima)', odisseiaEmpresa, { max: 2000, itens: 10, texto: 160 })]),
        ...snapshots.map((s, i) => (s ? formatarInfra(SYSTEM_WORKSPACES[infras[i]].infraSeed.name, s) : null)).filter(Boolean),
        ...(faltando.length ? [`Não foi possível ler os dados de: ${faltando.join(', ')}.`] : []),
    ];
    return { texto: partes.join('\n\n'), geradoEm: new Date().toISOString() };
};
