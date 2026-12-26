import { isSystemWorkspaceKey, SYSTEM_WORKSPACES } from './system-workspace.js';
import { businessError } from './catalog.js';

// Plano Odisseia por BU e por produto. Mesmo formato do Odisseia pessoal (tema do ano, temas e metas por trimestre,
// meses e semanas), guardado em `aln_bu_odisseia`. `produto` vazio = a BU inteira.
export const BU_PRODUCTS = Object.fromEntries(Object.values(SYSTEM_WORKSPACES).map(w => [w.key, w.products]));
export const ODISSEIA_ANOS = [2027, 2028, 2029, 2030, 2031];
// Nível mais alto: a Odisseia da Empresa (acima das BUs). Não é uma infra e não tem produtos.
export const EMPRESA_KEY = 'empresa';

const texto = (v, max) => {
    if (v === undefined || v === null) return '';
    return String(v).trim().slice(0, max);
};
const inteiro = (v, min, max, nome) => {
    const n = Number(v);
    if (!Number.isInteger(n) || n < min || n > max) throw businessError(`${nome} inválido.`, 400);
    return n;
};

/** Valida a BU, o produto e o ano; devolve o escopo normalizado. */
export const validarEscopo = ({ key, produto, ano }) => {
    if (key !== EMPRESA_KEY && !isSystemWorkspaceKey(key)) throw businessError('BU desconhecida.', 400);
    const prod = String(produto || '');
    if (prod && !(BU_PRODUCTS[key] || []).includes(prod)) throw businessError('Produto desconhecido para esta BU.', 400);
    const a = ano === undefined ? undefined : Number(ano);
    if (a !== undefined && !ODISSEIA_ANOS.includes(a)) throw businessError(`A Odisseia vai de ${ODISSEIA_ANOS[0]} a ${ODISSEIA_ANOS.at(-1)}.`, 400);
    return { key, produto: prod, ano: a };
};

// Alvos de cada trimestre, guardados como `objetivos_q1`, `metas_q1`, `projetos_q1`… (não colidem com `meta_<id>_q<t>`).
export const TIPOS_ALVO = ['objetivos', 'metas', 'projetos'];
const itensAlvo = v => (Array.isArray(v) ? v : []).map(i => texto(i, 160)).filter(Boolean).slice(0, 6);

// Revisão de Ciclos: uma revisão por período, em `rev_ano`, `rev_q<t>`, `rev_m<m>` e `rev_s<s>`.
const STATUS = ['feito', 'parcial', 'nao'];
const CICLOS = {
    ano: { chave: () => 'rev_ano', vereditos: [], notas: ['provou', 'abandonar', 'aposta'] },
    trimestre: { chave: n => `rev_q${inteiro(n, 1, 4, 'Trimestre')}`, vereditos: ['manter', 'ajustar', 'cortar'], notas: ['aprendizado'] },
    mes: { chave: n => `rev_m${inteiro(n, 1, 12, 'Mês')}`, vereditos: STATUS, notas: ['funcionou', 'travou', 'muda'] },
    semana: { chave: n => `rev_s${inteiro(n, 1, 53, 'Semana')}`, vereditos: STATUS, notas: ['vitoria', 'trava', 'proximo'] },
};

/** Só o que o ciclo aceita entra: veredito, status por texto do alvo e notas. */
const montarRevisao = (ciclo, revisao, agora = new Date()) => {
    const r = revisao && typeof revisao === 'object' ? revisao : {};
    const veredito = texto(r.veredito, 16);
    if (veredito && !ciclo.vereditos.includes(veredito)) throw businessError('Veredito inválido.', 400);
    const itens = lista(r.itens, 18, 'Itens')
        .map(i => ({ tipo: String(i?.tipo || ''), texto: texto(i?.texto, 160), status: String(i?.status || '') }))
        .filter(i => TIPOS_ALVO.includes(i.tipo) && i.texto && STATUS.includes(i.status));
    const notas = Object.fromEntries(ciclo.notas.map(k => [k, texto(r.notas?.[k], 600)]).filter(([, v]) => v));
    return { veredito, itens, notas, em: agora.toISOString() };
};

/** Traduz uma ação da Odisseia (mesmos nomes e argumentos da pessoal) em { palavra?, campos }. */
export const montarAlteracao = (acao, args = {}) => {
    switch (acao) {
        case 'salvarAnoRegistro': {
            const out = { campos: {} };
            if (args.palavra !== undefined) out.palavra = texto(args.palavra, 80);
            if (args.direcionamentoCentral !== undefined) out.campos.dir_ano = texto(args.direcionamentoCentral, 240);
            return out;
        }
        case 'salvarTemaTrimestre': {
            const t = inteiro(args.trimestre, 1, 4, 'Trimestre');
            const tema = texto(args.tema, 80);
            if (!tema) throw businessError('Informe o tema do trimestre.', 400);
            const campos = { [String(t)]: tema };
            if (args.papelEstrategico !== undefined) campos[`papel_${t}`] = texto(args.papelEstrategico, 200);
            if (args.focoDominante !== undefined) campos[`foco_${t}`] = texto(args.focoDominante, 200);
            return { campos };
        }
        case 'salvarEstrategiaTrimestre': {
            const t = inteiro(args.trimestre, 1, 4, 'Trimestre');
            // Só os tipos enviados são trocados; lista vazia apaga.
            return { campos: Object.fromEntries(TIPOS_ALVO.filter(k => args[k] !== undefined).map(k => [`${k}_q${t}`, itensAlvo(args[k])])) };
        }
        case 'salvarMesOdisseia': {
            const m = inteiro(args.mes, 1, 12, 'Mês');
            return { campos: { [`mes_${m}_tema`]: texto(args.tema, 80), [`mes_${m}_marco`]: texto(args.marco, 240), [`mes_${m}_revisao`]: texto(args.revisao, 240) } };
        }
        case 'salvarSemanaOdisseia': {
            const s = inteiro(args.semana, 1, 53, 'Semana');
            return { campos: { [`sem_${s}_alvo`]: texto(args.alvo, 160) } };
        }
        case 'salvarRevisaoCiclo': {
            const ciclo = Object.hasOwn(CICLOS, args.ciclo) ? CICLOS[args.ciclo] : null;
            if (!ciclo) throw businessError('Ciclo de revisão inválido.', 400);
            return { campos: { [ciclo.chave(args.numero)]: montarRevisao(ciclo, args.revisao) } };
        }
        case 'salvarMetaTrimestre': {
            const t = inteiro(args.trimestre, 1, 4, 'Trimestre');
            const id = String(args.metaId || '');
            if (!/^[\w-]{1,64}$/.test(id)) throw businessError('Meta inválida.', 400);
            return { campos: { [`meta_${id}_q${t}`]: texto(args.alvoTrimestral, 160) } };
        }
        default:
            throw businessError('Ação da Odisseia desconhecida.', 400);
    }
};

const lista = (v, max, nome) => {
    if (v === undefined || v === null) return [];
    if (!Array.isArray(v) || v.length > max) throw businessError(`${nome} inválido.`, 400);
    return v;
};

/** Converte um ano do JSON importado (tema, direcao, trimestres, meses, semanas) em { palavra?, campos }. */
export const montarAnoImportado = (item = {}) => {
    if (!item || typeof item !== 'object') throw businessError('Ano inválido na importação.', 400);
    const campos = {};
    let palavra;
    const junta = alt => { if (alt.palavra !== undefined) palavra = alt.palavra; Object.assign(campos, alt.campos); };
    if (item.tema !== undefined || item.direcao !== undefined) {
        junta(montarAlteracao('salvarAnoRegistro', { palavra: item.tema, direcionamentoCentral: item.direcao }));
    }
    lista(item.trimestres, 4, 'Trimestres').forEach((t, i) => {
        if (!t) return;
        if (texto(t.tema, 80)) junta(montarAlteracao('salvarTemaTrimestre', { trimestre: i + 1, tema: t.tema, papelEstrategico: t.papel, focoDominante: t.foco }));
        const alvos = Object.fromEntries(TIPOS_ALVO.filter(k => itensAlvo(t[k]).length).map(k => [k, t[k]]));
        junta(montarAlteracao('salvarEstrategiaTrimestre', { trimestre: i + 1, ...alvos }));
    });
    for (const m of lista(item.meses, 12, 'Meses')) junta(montarAlteracao('salvarMesOdisseia', m || {}));
    for (const s of lista(item.semanas, 53, 'Semanas')) junta(montarAlteracao('salvarSemanaOdisseia', s || {}));
    return { palavra, campos };
};

/** Mesmo formato de `alinhamento:getAno` (campos pessoais vazios) para o app reaproveitar o parser. */
export const formatarAno = (ano, row, hoje = new Date()) => ({
    ano,
    data: `${ano}-01-01`,
    deadline: `${ano}-12-31`,
    atual: hoje.getUTCFullYear() === ano,
    palavra: row?.palavra || null,
    temasTrimestres: row?.dados || {},
    revisado: !!row,
    expectativas: null, performance: null, scorePerformance: null, nota: null,
    livros: { total: 0, lidos: 0, lista: [] },
    metas: [], metasPlanner: [],
});

export const createBuOdisseiaService = pool => {
    const get = async (owner, args = {}) => {
        const { key, produto, ano } = validarEscopo(args);
        if (ano === undefined) throw businessError('Informe o ano.', 400);
        const row = (await pool.query('SELECT palavra, dados FROM aln_bu_odisseia WHERE owner_email=$1 AND bu_key=$2 AND produto=$3 AND ano=$4', [owner, key, produto, ano])).rows[0];
        return formatarAno(ano, row);
    };

    const save = async (owner, args = {}) => {
        const { key, produto, ano } = validarEscopo(args);
        if (ano === undefined) throw businessError('Informe o ano.', 400);
        const { palavra, campos } = montarAlteracao(String(args.acao || ''), { ...args, ano: undefined });
        await pool.query(
            `INSERT INTO aln_bu_odisseia(owner_email,bu_key,produto,ano,palavra,dados) VALUES($1,$2,$3,$4,$5,$6::jsonb)
             ON CONFLICT (owner_email,bu_key,produto,ano) DO UPDATE SET
               palavra = CASE WHEN $7::boolean THEN EXCLUDED.palavra ELSE aln_bu_odisseia.palavra END,
               dados = aln_bu_odisseia.dados || EXCLUDED.dados, updated_at = NOW()`,
            [owner, key, produto, ano, palavra ?? null, JSON.stringify(campos), palavra !== undefined]);
        return { success: true };
    };

    /** Importa o plano devolvido por uma IA: até 5 anos, um upsert por ano. `replace` troca o plano (mantém `meta_*` e as revisões `rev_*`). */
    const importar = async (owner, args = {}) => {
        const { key, produto } = validarEscopo({ key: args.key, produto: args.produto });
        const anos = lista(args.anos, ODISSEIA_ANOS.length, 'Anos');
        if (!anos.length) throw businessError('Nada para importar.', 400);
        // Valida tudo antes de gravar qualquer ano.
        const itens = anos.map(item => {
            const { ano } = validarEscopo({ key, produto, ano: item?.ano });
            if (ano === undefined) throw businessError('Informe o ano.', 400);
            return { ano, ...montarAnoImportado(item) };
        });
        if (new Set(itens.map(i => i.ano)).size !== itens.length) throw businessError('Ano repetido na importação.', 400);
        const replace = args.replace === true;
        for (const { ano, palavra, campos } of itens) {
            await pool.query(
                `INSERT INTO aln_bu_odisseia(owner_email,bu_key,produto,ano,palavra,dados) VALUES($1,$2,$3,$4,$5,$6::jsonb)
                 ON CONFLICT (owner_email,bu_key,produto,ano) DO UPDATE SET
                   palavra = CASE WHEN $7::boolean THEN EXCLUDED.palavra ELSE aln_bu_odisseia.palavra END,
                   dados = CASE WHEN $8::boolean
                     THEN COALESCE((SELECT jsonb_object_agg(k, v) FROM jsonb_each(aln_bu_odisseia.dados) AS e(k, v) WHERE k LIKE 'meta\\_%' OR k LIKE 'rev\\_%'), '{}'::jsonb) || EXCLUDED.dados
                     ELSE aln_bu_odisseia.dados || EXCLUDED.dados END,
                   updated_at = NOW()`,
                [owner, key, produto, ano, palavra ?? null, JSON.stringify(campos), palavra !== undefined, replace]);
        }
        return { success: true, anos: itens.length };
    };

    /** Resumo da Odisseia (BU e produtos) para o dossiê do Jarvis. */
    const resumo = async (owner, key) => {
        const rows = (await pool.query('SELECT produto, ano, palavra, dados FROM aln_bu_odisseia WHERE owner_email=$1 AND bu_key=$2 ORDER BY produto, ano', [owner, key]).catch(() => ({ rows: [] }))).rows;
        return rows.map(r => ({
            escopo: r.produto || 'BU inteira', ano: r.ano, temaDoAno: r.palavra || null, direcao: r.dados?.dir_ano || null,
            trimestres: [1, 2, 3, 4].map(t => r.dados?.[String(t)] || null),
        }));
    };

    return { get, save, importar, resumo };
};
