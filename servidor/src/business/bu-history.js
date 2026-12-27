// O app da BU só informa o MRR de hoje: a série histórica é montada com uma foto por mês,
// atualizada a cada leitura da Visão geral (`aln_business_mrr_snapshots`).
export const recordAndListHistory = async (pool, owner, key, metrics, now = new Date()) => {
    // Sem a operação do app, o MRR viria zerado: não grava por cima de um mês bom.
    if (metrics.temOperacao) {
        const { mrr, custoMensal, clientesAtivos } = metrics.kpis;
        await pool.query(
            `INSERT INTO aln_business_mrr_snapshots(owner_email,bu_key,mes,mrr,custo,clientes) VALUES($1,$2,$3,$4,$5,$6)
             ON CONFLICT (owner_email,bu_key,mes) DO UPDATE SET mrr=EXCLUDED.mrr, custo=EXCLUDED.custo, clientes=EXCLUDED.clientes, updated_at=NOW()`,
            [owner, key, now.toISOString().slice(0, 7), mrr, custoMensal, clientesAtivos]);
    }
    const r = await pool.query(
        `SELECT mes, mrr::float8 AS mrr, custo::float8 AS custo, clientes FROM aln_business_mrr_snapshots
         WHERE owner_email=$1 AND bu_key=$2 ORDER BY mes DESC LIMIT 12`, [owner, key]);
    return r.rows.reverse();
};
