import { isSystemWorkspaceKey } from './system-workspace.js';
import { businessError } from './catalog.js';

// Clientes de cada infra num formato único, com pagante/piloto calculado a partir do app e corrigido
// à mão quando preciso (`aln_business_infra_clients`). Quem não é nem um nem outro não conta.
export const TIPOS = ['pagante', 'piloto', 'demo'];

const round2 = n => Math.round((Number(n) || 0) * 100) / 100;
const hojeISO = () => new Date().toISOString().slice(0, 10);
const maisRecente = (...datas) => datas.filter(Boolean).sort((a, b) => new Date(b) - new Date(a))[0] || null;

const cliente = (ref, nome, auto, mensalidade, extra = {}) => ({
    ref: String(ref || ''),
    nome: nome || String(ref || ''),
    auto,
    mensalidade: round2(mensalidade),
    ultimoUso: null,
    fonteUso: '',
    semanasComUso: null,
    veiculosEmEstoque: null,
    estoqueMexidoEm: null,
    ...extra,
});

// Cada entrada lê a lista própria do app (campo `resumo` à parte) e devolve o formato único.
const ADAPTADORES = {
    imobgrowth: ['clientesWhiteLabel', t => {
        const ativo = t.status === 'active';
        const paga = ativo && t.has_paid_invoice && Number(t.monthly_fee) > 0 && !['cancelado', 'cortesia'].includes(t.payment_status);
        const testando = ativo && !t.has_paid_invoice && String(t.trial_ends_at || '') >= hojeISO();
        return cliente(t.slug, t.name, paga ? 'pagante' : testando ? 'piloto' : '', t.monthly_fee,
            { ultimoUso: t.last_seen_at || null, fonteUso: 'app do corretor' });
    }],
    'growth-restaurante': ['restaurantes', r => cliente(r.slug, r.nome,
        r.pagamento === 'em_dia' && !r.suspenso ? 'pagante' : r.pagamento === 'teste' && !r.suspenso ? 'piloto' : '', r.mensalidade,
        { ultimoUso: maisRecente(r.ultimaVenda, r.pdvVistoEm), fonteUso: 'venda ou PDV' })],
    fightgrowth: ['academias', a => cliente(a.slug, a.nome,
        !a.vigente ? '' : a.situacao === 'pilot' ? 'piloto' : a.mensalidade > 0 ? 'pagante' : '', a.mensalidade,
        { ultimoUso: a.alunosNoAppEm || null, fonteUso: 'app dos alunos' })],
    autogrowth: ['lojas', l => cliente(l.slug, l.nome, '', 0, {
        ultimoUso: l.ultimoUso, fonteUso: 'app da loja', semanasComUso: l.semanasComUso,
        veiculosEmEstoque: l.veiculosEmEstoque, estoqueMexidoEm: l.estoqueMexidoEm,
    })],
};

/** null quando a operação do app não foi lida (aí os KPIs do resumo continuam valendo). */
export const listarClientes = (key, operacao, correcoes = []) => {
    const [campo, adaptar] = ADAPTADORES[key] || [];
    if (!campo || !Array.isArray(operacao?.[campo])) return null;
    const porRef = new Map(correcoes.map(c => [c.ref, c]));
    return operacao[campo].map(linha => {
        const c = adaptar(linha);
        const correcao = porRef.get(c.ref);
        const mensalidadeManual = correcao?.mensalidade == null ? null : round2(correcao.mensalidade);
        return {
            ...c,
            tipo: correcao?.tipo || c.auto,
            manual: !!correcao?.tipo,
            mensalidadeManual,
            mensalidade: mensalidadeManual ?? c.mensalidade,
        };
    });
};

export const kpisDeClientes = lista => {
    const pagantes = lista.filter(c => c.tipo === 'pagante');
    return {
        clientesAtivos: pagantes.length,
        clientesTotal: lista.filter(c => c.tipo !== 'demo').length,
        emTeste: lista.filter(c => c.tipo === 'piloto').length,
        mrr: round2(pagantes.reduce((s, c) => s + c.mensalidade, 0)),
    };
};

/** Tabela ainda não criada ou banco fora: segue só com o cálculo automático. */
export const lerCorrecoes = async (aln, owner, key) => aln
    ? aln.query('SELECT ref,tipo,mensalidade::float8 AS mensalidade FROM aln_business_infra_clients WHERE owner_email=$1 AND bu_key=$2', [owner, key])
        .then(r => r.rows || []).catch(() => [])
    : [];

const dias = data => Math.max(0, Math.floor((Date.now() - new Date(data).getTime()) / 86400000));

/** Linhas de pagantes e pilotos para o prompt de IA externa: sem nomes. */
export const resumirUso = lista => {
    const contagem = {};
    const linhas = (lista || []).filter(c => c.tipo === 'pagante' || c.tipo === 'piloto').slice(0, 20).map(c => {
        contagem[c.tipo] = (contagem[c.tipo] || 0) + 1;
        return `${c.tipo === 'piloto' ? 'Piloto' : 'Pagante'} ${contagem[c.tipo]}: ` + [
            c.ultimoUso ? `último uso há ${dias(c.ultimoUso)} dias (${c.fonteUso})` : `sem uso registrado (${c.fonteUso})`,
            c.semanasComUso == null ? null : `usou em ${c.semanasComUso} das últimas 4 semanas`,
            c.veiculosEmEstoque == null ? null : `${c.veiculosEmEstoque} veículos em estoque`,
            c.veiculosEmEstoque == null ? null : c.estoqueMexidoEm ? `estoque mexido há ${dias(c.estoqueMexidoEm)} dias` : 'estoque nunca preenchido',
        ].filter(Boolean).join(', ');
    });
    return linhas.length ? linhas.join(' | ') : 'nenhum cliente marcado como pagante ou piloto';
};

export const createInfraClientsService = pool => ({
    save: async (owner, args = {}) => {
        const key = String(args.key || '');
        const ref = String(args.ref || '').trim().slice(0, 120);
        if (!isSystemWorkspaceKey(key) || !ref) throw businessError('Cliente desconhecido.', 400);
        const tipo = TIPOS.includes(args.tipo) ? args.tipo : '';
        const mensalidade = args.mensalidade == null || args.mensalidade === '' || !Number.isFinite(Number(args.mensalidade))
            ? null : Math.min(1e9, Math.max(0, round2(args.mensalidade)));
        // Sem tipo e sem valor = volta ao automático.
        if (!tipo && mensalidade === null) {
            await pool.query('DELETE FROM aln_business_infra_clients WHERE owner_email=$1 AND bu_key=$2 AND ref=$3', [owner, key, ref]);
        } else {
            await pool.query(
                `INSERT INTO aln_business_infra_clients(owner_email,bu_key,ref,tipo,mensalidade) VALUES($1,$2,$3,$4,$5)
                 ON CONFLICT (owner_email,bu_key,ref) DO UPDATE SET tipo=EXCLUDED.tipo, mensalidade=EXCLUDED.mensalidade, updated_at=NOW()`,
                [owner, key, ref, tipo, mensalidade]);
        }
        return { success: true };
    },
});
