import { businessError } from './catalog.js';

// Triforce › Placar do Dia: donos de negócio abordados por dia.
// Uma linha por dia em `aln_daily_outreach`; a meta do dia fica junto para o histórico não mudar depois.
const DIA = /^\d{4}-\d{2}-\d{2}$/;
const inteiro = (v, min, max) => Math.max(min, Math.min(max, Math.trunc(Number(v) || 0)));
const COLUNAS = "to_char(dia,'YYYY-MM-DD') AS dia, total, meta";

export const createDailyOutreachService = pool => ({
    list: async owner => (await pool.query(
        `SELECT ${COLUNAS} FROM aln_daily_outreach WHERE owner_email=$1 ORDER BY aln_daily_outreach.dia DESC LIMIT 400`,
        [owner])).rows,
    // O dia vem do aparelho (fuso do dono); a soma é feita no banco para não perder toques seguidos.
    add: async (owner, args = {}) => {
        if (!DIA.test(String(args.dia || ''))) throw businessError('Data inválida.', 400);
        const { rows } = await pool.query(
            `INSERT INTO aln_daily_outreach AS a (owner_email,dia,total,meta) VALUES ($1,$2,GREATEST(0,$3::int),$4)
             ON CONFLICT (owner_email,dia)
             DO UPDATE SET total=GREATEST(0, a.total + $3::int), meta=$4, updated_at=NOW()
             RETURNING ${COLUNAS}`,
            [owner, args.dia, inteiro(args.delta, -500, 500), inteiro(args.meta, 0, 10000)]);
        return rows[0];
    },
});
