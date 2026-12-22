// Triforce › Empresa › Cultura & Propósito › Crescimento & Capital: crescer com lucro ou queimando caixa,
// e se a empresa vai buscar investimento. Um documento por dono em `aln_business_capital`.
export const RITMOS = { lucro: 'crescer com lucro', equilibrio: 'reinvestir todo o lucro, sem operar no prejuízo', caixa: 'crescer rápido, mesmo queimando caixa' };
export const INVESTIMENTOS = { nao: 'não, só recursos próprios', talvez: 'talvez, conforme os resultados', sim: 'sim' };

const texto = (v, max) => String(v ?? '').trim().slice(0, max);
const numero = v => Math.min(1e12, Math.max(0, Math.round((Number(v) || 0) * 100) / 100));
const opcao = (v, opcoes) => (Object.hasOwn(opcoes, v) ? v : '');

/** '' e 0 = ainda não respondido. */
export const validarCapital = (args = {}) => ({
    ritmo: opcao(args.ritmo, RITMOS),
    queimaMaximaMensal: args.ritmo === 'caixa' ? numero(args.queimaMaximaMensal) : 0,
    investimento: opcao(args.investimento, INVESTIMENTOS),
    valorBuscado: args.investimento === 'nao' ? 0 : numero(args.valorBuscado),
    quandoBuscar: args.investimento === 'nao' ? '' : texto(args.quandoBuscar, 60),
    observacoes: texto(args.observacoes, 1000),
});

export const resumirCapital = dados => {
    const d = validarCapital(dados || {});
    if (!d.ritmo && !d.investimento && !d.observacoes) return 'Crescimento e capital: não respondido no sistema.';
    return [
        'CRESCIMENTO E CAPITAL (decisão do dono)',
        `Ritmo: ${RITMOS[d.ritmo] || 'não respondido'}${d.queimaMaximaMensal ? `; queima máxima de R$ ${d.queimaMaximaMensal}/mês` : ''}`,
        `Investimento externo: ${INVESTIMENTOS[d.investimento] || 'não respondido'}${d.valorBuscado ? `; valor R$ ${d.valorBuscado}` : ''}${d.quandoBuscar ? `; quando: ${d.quandoBuscar}` : ''}`,
        d.observacoes ? `Observações: ${d.observacoes}` : null,
    ].filter(Boolean).join('\n');
};

export const createCapitalService = pool => ({
    get: async owner => {
        const row = (await pool.query('SELECT dados FROM aln_business_capital WHERE owner_email=$1', [owner])).rows[0];
        return validarCapital(row?.dados || {});
    },
    save: async (owner, args) => {
        await pool.query(
            `INSERT INTO aln_business_capital(owner_email,dados) VALUES($1,$2::jsonb)
             ON CONFLICT (owner_email) DO UPDATE SET dados=EXCLUDED.dados, updated_at=NOW()`,
            [owner, JSON.stringify(validarCapital(args))]);
        return { success: true };
    },
});
