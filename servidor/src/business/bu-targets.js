import { isSystemWorkspaceKey } from './system-workspace.js';
import { businessError } from './catalog.js';
import { TARGET_METRICS, BU_STAGES } from './bu-metrics.js';

// Metas e perfil (responsável, estágio) de uma BU. A BU é a infra do sistema identificada por `system_key`.
export const createBuTargetsService = pool => {
    const infraId = async (owner, key) => {
        if (!isSystemWorkspaceKey(key)) throw businessError('BU desconhecida.', 400);
        const row = (await pool.query('SELECT id FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key=$2 LIMIT 1', [owner, key])).rows[0];
        if (!row) throw businessError('Infraestrutura da BU ainda não foi criada.', 404);
        return row.id;
    };

    const saveTarget = async (owner, key, args = {}) => {
        const id = await infraId(owner, key);
        const metric = String(args.metric || '');
        if (!TARGET_METRICS.includes(metric)) throw businessError('Métrica inválida.', 400);
        const target = Number(args.target);
        if (!Number.isFinite(target) || target === 0 || Math.abs(target) > 1e12) throw businessError('Informe um valor de meta válido.', 400);
        const dueOn = String(args.dueOn || '').slice(0, 10);
        if (!/^\d{4}-\d{2}-\d{2}$/.test(dueOn) || Number.isNaN(Date.parse(dueOn))) throw businessError('Informe um prazo válido (AAAA-MM-DD).', 400);
        const note = String(args.note || '').slice(0, 500);
        const { rows } = await pool.query(
            `INSERT INTO aln_business_targets(owner_email,infrastructure_id,metric,target,due_on,note) VALUES($1,$2,$3,$4,$5,$6)
             ON CONFLICT (infrastructure_id,metric,due_on) DO UPDATE SET target=EXCLUDED.target, note=EXCLUDED.note, updated_at=NOW()
             WHERE aln_business_targets.owner_email=EXCLUDED.owner_email RETURNING id`,
            [owner, id, metric, target, dueOn, note]);
        return { id: rows[0]?.id ?? null };
    };

    const removeTarget = async (owner, key, targetId) => {
        const id = await infraId(owner, key);
        const r = await pool.query('DELETE FROM aln_business_targets WHERE id=$1 AND owner_email=$2 AND infrastructure_id=$3', [String(targetId || ''), owner, id]);
        return { removed: r.rowCount || 0 };
    };

    const saveProfile = async (owner, key, args = {}) => {
        const id = await infraId(owner, key);
        const stage = String(args.stage || '');
        if (!BU_STAGES.includes(stage)) throw businessError('Estágio inválido.', 400);
        const responsible = String(args.responsible || '').trim().slice(0, 120);
        await pool.query('UPDATE aln_business_infrastructures SET responsible=$3, stage=$4, updated_at=NOW() WHERE id=$1 AND owner_email=$2', [id, owner, responsible, stage]);
        return { responsible, stage };
    };

    return { saveTarget, removeTarget, saveProfile };
};
