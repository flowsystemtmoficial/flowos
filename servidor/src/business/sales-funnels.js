import { isSystemWorkspaceKey } from './system-workspace.js';
import { businessError } from './catalog.js';

// Triforce › Funil de Vendas: funis por infra e estratégias próprias do dono (`kind` = 'modelo').
// Uma linha por funil em `aln_sales_funnels`; o conteúdo (etapas, metas, reais) fica em `dados`.
export const TIPOS_FUNIL = ['funil', 'modelo'];
export const STATUS_FUNIL = ['rascunho', 'rodando', 'encerrado'];
const MAX_ETAPAS = 30;
const MAX_ITENS = 20;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const texto = (v, max) => String(v ?? '').trim().slice(0, max);
const numero = (v, max = 1e9) => Math.min(max, Math.max(0, Math.round((Number(v) || 0) * 100) / 100));
/** Vazio continua vazio: "ainda não medi" é diferente de zero. */
const opcional = (v, max) => (v === null || v === undefined || v === '' ? null : numero(v, max));
const data = v => (/^\d{4}-\d{2}-\d{2}$/.test(String(v ?? '')) ? String(v) : '');

const validarEtapa = (e, i) => {
    const nome = texto(e?.nome, 120);
    if (!nome) throw businessError('Toda etapa precisa de um nome.', 400);
    const checklist = Array.isArray(e.checklist) ? e.checklist : [];
    return {
        id: texto(e.id, 40) || `etapa-${i + 1}`,
        nome,
        medida: texto(e.medida, 60),
        taxa: opcional(e.taxa, 100),
        real: opcional(e.real),
        venda: e.venda === true,
        lead: e.lead === true,
        fixa: opcional(e.fixa),
        dias: Math.max(-365, Math.min(365, Math.trunc(Number(e.dias) || 0))),
        checklist: checklist.slice(0, MAX_ITENS)
            .map(c => ({ t: texto(c?.t, 200), ok: c?.ok === true }))
            .filter(c => c.t),
        link: texto(e.link, 500),
        notas: texto(e.notas, 2000),
        tarefa: e.tarefa === true,
    };
};

export const validarFunil = (args = {}) => {
    const kind = TIPOS_FUNIL.includes(args.kind) ? args.kind : 'funil';
    const nome = texto(args.nome, 120);
    if (!nome) throw businessError('Dê um nome ao funil.', 400);
    const etapas = args.etapas ?? [];
    if (!Array.isArray(etapas) || etapas.length > MAX_ETAPAS) throw businessError('Lista de etapas inválida.', 400);
    const infra = texto(args.infra, 60);
    if (infra && !isSystemWorkspaceKey(infra)) throw businessError('Infraestrutura desconhecida.', 400);
    return {
        kind,
        // Estratégia própria vale para qualquer infra.
        infra: kind === 'modelo' ? '' : infra,
        dados: {
            nome,
            estrategia: texto(args.estrategia, 40) || 'custom',
            descricao: texto(args.descricao, 600),
            status: STATUS_FUNIL.includes(args.status) ? args.status : STATUS_FUNIL[0],
            dataD: data(args.dataD),
            vendas: numero(args.vendas),
            ticket: numero(args.ticket),
            investimento: numero(args.investimento),
            investimentoReal: numero(args.investimentoReal),
            proximoId: UUID.test(args.proximoId || '') ? args.proximoId : '',
            funcionou: texto(args.funcionou, 2000),
            mudar: texto(args.mudar, 2000),
            etapas: etapas.map(validarEtapa),
        },
    };
};

const saida = r => ({ ...r.dados, id: r.id, kind: r.kind, infra: r.infra_key, updatedAt: r.updated_at });

export const createSalesFunnelService = pool => ({
    list: async owner => (await pool.query(
        'SELECT id, kind, infra_key, dados, updated_at FROM aln_sales_funnels WHERE owner_email=$1 ORDER BY updated_at DESC LIMIT 300',
        [owner])).rows.map(saida),
    save: async (owner, args = {}) => {
        const { kind, infra, dados } = validarFunil(args);
        const json = JSON.stringify(dados);
        if (!args.id) {
            const { rows } = await pool.query(
                'INSERT INTO aln_sales_funnels(owner_email,kind,infra_key,dados) VALUES($1,$2,$3,$4::jsonb) RETURNING id',
                [owner, kind, infra, json]);
            return { id: rows[0].id };
        }
        if (!UUID.test(args.id)) throw businessError('Funil inválido.', 400);
        const r = await pool.query(
            'UPDATE aln_sales_funnels SET kind=$3, infra_key=$4, dados=$5::jsonb, updated_at=NOW() WHERE id=$1 AND owner_email=$2',
            [args.id, owner, kind, infra, json]);
        if (!r.rowCount) throw businessError('Funil não encontrado.', 404);
        return { id: args.id };
    },
    remove: async (owner, args = {}) => {
        if (!UUID.test(args.id || '')) throw businessError('Funil inválido.', 400);
        await pool.query('DELETE FROM aln_sales_funnels WHERE id=$1 AND owner_email=$2', [args.id, owner]);
        return { success: true };
    },
});
