import { isSystemWorkspaceKey, SYSTEM_WORKSPACES } from './system-workspace.js';
import { businessError } from './catalog.js';

// Equipe da empresa (Triforce › Empresa › Equipe): quem trabalha hoje, contratações planejadas e
// quanto dá para contratar em 2027. Um documento por dono em `aln_business_team`.
export const VINCULOS = ['socio', 'clt', 'pj', 'freelancer', 'estagio'];
export const SITUACOES = ['atual', 'planejado'];
// As mesmas chaves de `FRONTS` em pagina/components/imobgrowth/gestao/team/model.ts.
export const FRENTES = ['produto', 'marketing', 'vendas', 'atendimento', 'gestao'];

const texto = (v, max) => String(v ?? '').trim().slice(0, max);
const numero = (v, max) => Math.min(max, Math.max(0, Math.round((Number(v) || 0) * 100) / 100));
const um = (v, lista) => (lista.includes(v) ? v : lista[0]);

export const validarEquipe = (args = {}) => {
    const membros = args.membros ?? [];
    if (!Array.isArray(membros) || membros.length > 60) throw businessError('Lista de equipe inválida.', 400);
    return {
        membros: membros.map(m => {
            const funcao = texto(m?.funcao, 120);
            if (!funcao) throw businessError('Informe a função de cada pessoa.', 400);
            const percentualMrr = numero(m.percentualMrr, 100);
            return {
                nome: texto(m.nome, 120),
                funcao,
                // '' = empresa toda.
                area: isSystemWorkspaceKey(m.area) ? m.area : '',
                vinculo: um(m.vinculo, VINCULOS),
                situacao: um(m.situacao, SITUACOES),
                horasSemana: numero(m.horasSemana, 168),
                disponibilidade: texto(m.disponibilidade, 300),
                // Com percentual do MRR o custo em reais é calculado na tela, nunca gravado.
                custoMensal: percentualMrr ? 0 : numero(m.custoMensal, 1e9),
                percentualMrr,
                // Conta do sistema (auth_users) vinculada à pessoa; 0 = sem vínculo.
                userId: Math.trunc(numero(m.userId, 2147483647)),
                lider: m.lider === true,
                quando: texto(m.quando, 40),
                habilidades: (Array.isArray(m.habilidades) ? m.habilidades : []).map(h => texto(h, 120)).filter(Boolean).slice(0, 20),
                frentes: FRENTES.filter(f => Array.isArray(m.frentes) && m.frentes.includes(f)),
            };
        }),
        orcamentoContratacaoMensal: numero(args.orcamentoContratacaoMensal, 1e9),
        observacoes: texto(args.observacoes, 1000),
    };
};

/** Texto da equipe para o prompt de IA externa: vai a função, nunca o nome da pessoa. */
export const resumirEquipe = dados => {
    const membros = dados?.membros || [];
    if (!membros.length && !dados?.orcamentoContratacaoMensal && !dados?.observacoes) return 'Equipe: não cadastrada no sistema.';
    const linha = m => [
        m.funcao,
        m.area ? (SYSTEM_WORKSPACES[m.area]?.infraSeed.name || m.area) : 'empresa toda',
        m.vinculo,
        m.lider ? 'lidera' : null,
        m.horasSemana ? `${m.horasSemana}h/semana` : null,
        m.disponibilidade ? `disponibilidade: ${m.disponibilidade}` : null,
        m.percentualMrr ? `${m.percentualMrr}% do MRR do ImobGrowth` : m.custoMensal ? `R$ ${m.custoMensal}/mês` : null,
        m.quando ? `entrada: ${m.quando}` : null,
        m.habilidades?.length ? `habilidades: ${m.habilidades.join('; ')}` : null,
        m.frentes?.length ? `frentes: ${m.frentes.join('; ')}` : null,
    ].filter(Boolean).join(', ');
    // Só aponta buraco depois que alguém foi marcado; antes disso tudo pareceria descoberto.
    const marcadas = membros.some(m => m.frentes?.length);
    const semNinguem = FRENTES.filter(f => !membros.some(m => m.situacao === 'atual' && m.frentes?.includes(f)));
    const bloco = (titulo, situacao) => {
        const lista = membros.filter(m => m.situacao === situacao);
        return `${titulo} (${lista.length}): ${lista.map(linha).join(' | ') || 'ninguém'}`;
    };
    return [
        'EQUIPE DA EMPRESA',
        bloco('Trabalham hoje', 'atual'),
        bloco('Contratações planejadas', 'planejado'),
        marcadas && semNinguem.length ? `Frentes sem ninguém hoje: ${semNinguem.join(', ')}` : null,
        `Orçamento mensal para contratar em 2027: ${dados.orcamentoContratacaoMensal ? `R$ ${dados.orcamentoContratacaoMensal}` : 'não informado'}`,
        dados.observacoes ? `Observações: ${dados.observacoes}` : null,
        membros.some(m => m.situacao === 'atual' && m.disponibilidade)
            ? 'O plano precisa caber nesse tempo: não planeje tarefas fora da disponibilidade informada.'
            : null,
    ].filter(Boolean).join('\n');
};

export const createTeamService = pool => ({
    get: async owner => {
        const row = (await pool.query('SELECT dados FROM aln_business_team WHERE owner_email=$1', [owner])).rows[0];
        return { membros: [], orcamentoContratacaoMensal: 0, observacoes: '', ...(row?.dados || {}) };
    },
    save: async (owner, args) => {
        const dados = validarEquipe(args);
        await pool.query(
            `INSERT INTO aln_business_team(owner_email,dados) VALUES($1,$2::jsonb)
             ON CONFLICT (owner_email) DO UPDATE SET dados=EXCLUDED.dados, updated_at=NOW()`,
            [owner, JSON.stringify(dados)]);
        return { success: true };
    },
});
