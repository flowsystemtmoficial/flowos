// Operação real do AutoFlow vista como o "app" do AutoGrowth: cada revenda é um cliente, com o uso do
// app e o movimento do estoque. O AutoFlow não cobra a revenda, então pagante e piloto são marcados à
// mão (Triforce › Empresa › Infraestruturas). Sem dados pessoais dos compradores.
const qSafe = async (pool, sql, params = []) => pool ? pool.query(sql, params).then(r => r.rows || []).catch(() => []) : [];

export const buildAutoOperation = async ({ autoflow }) => {
    if (!autoflow) return null;
    const [agencias, veiculos, uso] = await Promise.all([
        qSafe(autoflow, 'SELECT id,name,slug,status,created_at::text AS created_at FROM auto_agencies ORDER BY created_at DESC LIMIT 200'),
        qSafe(autoflow, `SELECT agency_id AS id,
            COUNT(*) FILTER (WHERE status='stock')::int AS em_estoque,
            MAX(GREATEST(created_at,updated_at))::text AS mexido_em
            FROM auto_vehicles GROUP BY agency_id`),
        // Semanas (blocos de 7 dias até hoje) com pelo menos um dia de uso, nas últimas 4.
        qSafe(autoflow, `SELECT agency_id AS id, MAX(dia)::text AS ultimo_dia,
            COUNT(DISTINCT (CURRENT_DATE - dia) / 7) FILTER (WHERE dia > CURRENT_DATE - 28)::int AS semanas
            FROM auto_usage_days GROUP BY agency_id`),
    ]);
    const por = rows => new Map(rows.map(r => [String(r.id), r]));
    const veiculosDe = por(veiculos), usoDe = por(uso);

    const lojas = agencias.map(a => {
        const v = veiculosDe.get(String(a.id));
        const u = usoDe.get(String(a.id));
        return {
            slug: a.slug,
            nome: a.name,
            criadoEm: a.created_at,
            suspensa: a.status === 'inactive',
            veiculosEmEstoque: v?.em_estoque || 0,
            estoqueMexidoEm: v?.mexido_em || null,
            ultimoUso: u?.ultimo_dia || null,
            semanasComUso: u?.semanas || 0,
        };
    });
    return {
        resumo: {
            lojasTotal: lojas.length,
            veiculosEmEstoque: lojas.reduce((s, l) => s + l.veiculosEmEstoque, 0),
        },
        lojas,
        observacao: 'Semanas com uso contam a partir da publicação do registro de uso do AutoFlow.',
    };
};
