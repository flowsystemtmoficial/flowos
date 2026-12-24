// Escopo por papel do Jarvis. O app manda o prompt do especialista junto da pergunta
// ("[PAPEL ATIVO: <nome> (<função>)]\n<prompt>\n\nSOLICITAÇÃO:\n<pergunta>"); aqui separamos os dois.
// O Jarvis de Posicionamento recebe um contexto próprio: com o dossiê inteiro, a infra mais pesada
// (site, operação, leads) dominava a resposta.
import { createBusinessService } from '../business/service.js';
import { instagramMentorRecord } from '../business/instagram-profile.js';
import { SYSTEM_WORKSPACES } from '../business/system-workspace.js';
import { sanitizeMentorData } from './catalog.js';
import { selectMemoryContext } from './memory-context.js';
import { ecosystemPortfolioRecord } from './portfolio.js';

export const POSITIONING_ROLE = 'Jarvis · Posicionamento';
const REQUEST_MARKER = '\n\nSOLICITAÇÃO:\n';

/** `role` é nulo no Jarvis Supremo (sem prefixo); `question` é o que o usuário de fato escreveu. */
export const parseRole = question => {
    const text = String(question || '');
    const role = text.match(/^\[PAPEL ATIVO: ([^(\]\n]+?) \(/)?.[1] || null;
    const at = role ? text.indexOf(REQUEST_MARKER) : -1;
    return { role, question: at >= 0 ? text.slice(at + REQUEST_MARKER.length) : text };
};

export const isPositioning = role => role === POSITIONING_ROLE;

/** Começo das mensagens `user` de um papel, para filtrar o histórico. */
export const rolePrefix = role => `[PAPEL ATIVO: ${role} (`;

const qSafe = async (pool, sql, params) => pool ? pool.query(sql, params).then(r => r.rows || []).catch(() => []) : [];

const HEAVY = /^(owner_email|blocks|blocks_json|details|photo_urls|cover_url|logo_url|image|image_url|images|svg|html|raw_html)$/i;
const brief = row => Object.fromEntries(Object.entries(row || {})
    .filter(([key, value]) => !HEAVY.test(key) && value !== null && value !== '')
    .map(([key, value]) => [key, typeof value === 'string' ? value.slice(0, 600) : value]));

// Mesmo recorte e mesmo teto para todas as infras: nenhuma ganha mais espaço que a outra.
const LIMIT = 8;
const take = rows => (rows || []).slice(0, LIMIT).map(brief);

const loadBrands = async (aln, owner) => {
    if (!aln) return { infras: [], outras: { marcas: [], ofertas: [] } };
    let business = {};
    try { business = await createBusinessService(aln).list(owner); } catch { business = {}; }
    const todas = (await qSafe(aln, 'SELECT to_jsonb(i) AS raw FROM aln_business_infrastructures i WHERE owner_email=$1', [owner])).map(r => r.raw);
    const system = todas.filter(i => Object.hasOwn(SYSTEM_WORKSPACES, i.system_key ?? ''));
    // Arquivado ou preso a uma infra já apagada não entra: o Jarvis citaria um nome que não existe mais.
    const existentes = new Set(todas.map(i => String(i.id)));
    const vivas = rows => (rows || []).filter(r => r.status !== 'arquivada' && (!r.infrastructure_id || existentes.has(String(r.infrastructure_id))));
    const of = (rows, id) => take(vivas(rows).filter(r => String(r.infrastructure_id ?? '') === id));
    const infras = system.map(infra => {
        const id = String(infra.id);
        const { name, market, niche, pains, mechanism, offer_definition: oferta, status } = infra;
        return {
            ...brief({ nome: name, mercado: market, nicho: niche, dores: pains, mecanismo: mechanism, definicaoDaOferta: oferta, status }),
            personas: of(business.personas, id),
            marcas: of(business.brands, id),
            ofertas: of(business.offers, id),
        };
    });
    const ids = new Set(system.map(i => String(i.id)));
    const fora = rows => vivas(rows).filter(r => !ids.has(String(r.infrastructure_id ?? ''))).slice(0, 20).map(brief);
    return { infras, outras: { marcas: fora(business.brands), ofertas: fora(business.offers) } };
};

export const buildPositioningContext = async (pools, owner, question) => {
    const aln = pools.alinhamento, records = [], coverage = [];
    let partial = false, remaining = 120000;
    const push = (source, label, route, raw) => {
        const data = sanitizeMentorData(raw), size = JSON.stringify(data).length;
        if (size > remaining) { partial = true; return; }
        records.push({ id: `S${records.length + 1}`, source, label, route, data });
        remaining -= size;
    };

    if (aln) {
        try {
            const memory = await selectMemoryContext(aln, owner, question, 'geral');
            coverage.push(memory.coverage);
            for (const row of memory.records) push(row.source, row.label, row.route, row.data);
        } catch { coverage.push({ source: 'tri_memory_entries', label: 'Memória do Triforce', available: false, total: 0, selected: 0 }); }
    }

    const [salvos, governantes, valores, identidades, negocios] = await Promise.all([
        qSafe(aln, "SELECT title,body,tags,updated_at::text AS atualizado_em FROM tri_memory_entries WHERE owner_email=$1 AND use_in_mentor=TRUE AND 'posicionamento'=ANY(tags) ORDER BY updated_at DESC LIMIT 40", [owner]),
        qSafe(aln, 'SELECT visao,proposito FROM aln_governantes WHERE owner_email=$1', [owner]),
        qSafe(aln, 'SELECT nome,declaracao,porque FROM aln_valores WHERE owner_email=$1 ORDER BY categoria,ordem', [owner]),
        qSafe(aln, 'SELECT to_jsonb(i) AS raw FROM aln_identities i WHERE owner_email=$1 ORDER BY created_at', [owner]),
        loadBrands(aln, owner),
    ]);
    push('triforce:posicionamento_salvo', 'Posicionamento já aprovado e salvo', '/alinhamento/memoria', { textos: salvos });
    push('triforce:posicionamento_marcas', 'Marcas, ofertas, nichos e personas (todas as infraestruturas, com o mesmo peso)', '/alinhamento/business', { infraestruturas: negocios.infras, foraDasInfraestruturas: negocios.outras });
    push('triforce:bussola_valores', 'Bússola, valores e identidades do fundador', '/alinhamento/governantes', { governantes: governantes[0] || null, valores, identidades: identidades.map(r => brief(r.raw)) });

    const portfolio = ecosystemPortfolioRecord();
    push(portfolio.source, portfolio.label, portfolio.route, portfolio.data);

    const instagram = await instagramMentorRecord(aln, owner);
    if (instagram) push(instagram.source, instagram.label, instagram.route, instagram.data);

    if (/\bbio|instagram|perfil|conteudo|conteúdo/i.test(question)) {
        const sites = await qSafe(pools.guardian, 'SELECT slug,title,subtitle,LEFT(bio,300) AS bio FROM bioflow_sites WHERE active=TRUE ORDER BY updated_at DESC LIMIT 10', []);
        push('triforce:bioflow', 'BioSites ativos (bio e títulos)', '/alinhamento/operacao/plataformas/bioflow', { biosites: sites });
    }

    push('triforce:limites_do_contexto', 'Limites deste contexto', '/alinhamento', {
        aviso: 'Contexto de posicionamento: financeiro, tarefas, operação dos produtos, clientes, leads e texto dos sites não foram carregados. Não conclua que não existem.',
    });
    return { at: new Date().toISOString(), records, coverage, partial };
};
