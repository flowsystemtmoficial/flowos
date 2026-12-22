// Triforce › Empresa › Região: de onde o dono atende. O app põe isso no começo de todo prompt de IA.
// Um documento por dono em `aln_business_region`.
const texto = (v, max) => String(v ?? '').trim().slice(0, max);

/** '' e 0 = ainda não respondido. */
export const validarRegiao = (args = {}) => ({
    cidade: texto(args.cidade, 120),
    estado: texto(args.estado, 60),
    horasDeslocamento: Math.min(48, Math.max(0, Math.round((Number(args.horasDeslocamento) || 0) * 10) / 10)),
    observacoes: texto(args.observacoes, 1000),
});

export const createRegionService = pool => ({
    get: async owner => {
        const row = (await pool.query('SELECT dados FROM aln_business_region WHERE owner_email=$1', [owner])).rows[0];
        return validarRegiao(row?.dados || {});
    },
    save: async (owner, args) => {
        await pool.query(
            `INSERT INTO aln_business_region(owner_email,dados) VALUES($1,$2::jsonb)
             ON CONFLICT (owner_email) DO UPDATE SET dados=EXCLUDED.dados, updated_at=NOW()`,
            [owner, JSON.stringify(validarRegiao(args))]);
        return { success: true };
    },
});
