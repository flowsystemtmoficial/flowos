// Triforce › Empresa › Região: de onde o dono atende. O app põe isso no começo de todo prompt de IA.
// Um documento por dono em `aln_business_region`.
const texto = (v, max) => String(v ?? '').trim().slice(0, max);
const horas = v => Math.min(48, Math.max(0, Math.round((Number(v) || 0) * 10) / 10));

/** Cidades do alcance: sem nome vazio nem repetido, no máximo 30. */
const cidades = v => {
    const vistas = new Map();
    for (const c of Array.isArray(v) ? v : []) {
        const nome = texto(c?.nome, 120);
        if (nome && !vistas.has(nome.toLowerCase())) vistas.set(nome.toLowerCase(), { nome, horas: horas(c.horas) });
    }
    return [...vistas.values()].slice(0, 30);
};

/** '' e 0 = ainda não respondido. */
export const validarRegiao = (args = {}) => ({
    cidade: texto(args.cidade, 120),
    estado: texto(args.estado, 60),
    horasDeslocamento: horas(args.horasDeslocamento),
    observacoes: texto(args.observacoes, 1000),
    cidades: cidades(args.cidades),
});

export const createRegionService = pool => ({
    get: async owner => {
        const row = (await pool.query('SELECT dados FROM aln_business_region WHERE owner_email=$1', [owner])).rows[0];
        return validarRegiao(row?.dados || {});
    },
    save: async (owner, args = {}) => {
        const dados = validarRegiao(args);
        // Cliente antigo não manda `cidades`: o `||` abaixo mantém as gravadas.
        if (args.cidades === undefined) delete dados.cidades;
        await pool.query(
            `INSERT INTO aln_business_region(owner_email,dados) VALUES($1,$2::jsonb)
             ON CONFLICT (owner_email) DO UPDATE SET dados=aln_business_region.dados || EXCLUDED.dados, updated_at=NOW()`,
            [owner, JSON.stringify(dados)]);
        return { success: true };
    },
});
