import { embedText } from './embeddings.js';

const SAO_PAULO_TZ = 'America/Sao_Paulo';

export const getSaoPauloDate = (date = new Date()) =>
    new Intl.DateTimeFormat('sv-SE', { timeZone: SAO_PAULO_TZ }).format(date);

const formatDateBr = (dayStr) => {
    const [y, m, d] = String(dayStr).split('-');
    return (y && m && d) ? `${d}/${m}/${y}` : dayStr;
};

const buildFallbackSummary = (dayStr, messages) => {
    const dateBr = formatDateBr(dayStr);
    const lines = [];
    for (const msg of messages) {
        const prefix = msg.role === 'user' ? 'Usuário' : 'Jarvis';
        const snippet = String(msg.body || '').replace(/\s+/g, ' ').trim().slice(0, 350);
        if (snippet) lines.push(`- ${prefix}: ${snippet}`);
    }
    return {
        title: `Contexto do dia ${dateBr}`.slice(0, 160),
        body: lines.join('\n').slice(0, 6000) || `Conversa registrada em ${dateBr}.`,
        tags: ['resumo-diario', dayStr],
    };
};

const consolidateOldDailySummaries = async (db, owner, summarizeDay) => {
    try {
        const oldDailies = (await db.query(
            `SELECT id, title, body, source, created_at
             FROM tri_memory_entries
             WHERE owner_email=$1 AND source LIKE 'daily_rollover:%' AND pinned=FALSE AND created_at < now() - interval '7 days'
             ORDER BY source ASC
             LIMIT 14`,
            [owner]
        )).rows;
        if (oldDailies.length < 7) return;

        const batch = oldDailies.slice(0, 7);
        const startDay = batch[0].source.replace('daily_rollover:', '');
        const endDay = batch[batch.length - 1].source.replace('daily_rollover:', '');
        const weeklySource = `weekly_rollover:${startDay}_${endDay}`;
        const exists = await db.query(
            'SELECT 1 FROM tri_memory_entries WHERE owner_email=$1 AND source=$2 LIMIT 1',
            [owner, weeklySource]
        );
        if (exists.rowCount) return;

        const mergedMessages = batch.map(r => ({ role: 'user', body: `${r.title}\n${r.body}` }));
        let summary = null;
        if (typeof summarizeDay === 'function') {
            try {
                summary = await summarizeDay({ dayStr: `${formatDateBr(startDay)} a ${formatDateBr(endDay)}`, messages: mergedMessages });
            } catch { /* fallback below */ }
        }
        const title = String(summary?.title || `Consolidado Semanal (${formatDateBr(startDay)} a ${formatDateBr(endDay)})`).slice(0, 160);
        const body = String(summary?.body || batch.map(r => `## ${r.title}\n${r.body}`).join('\n\n')).slice(0, 6000);
        const tags = ['resumo-semanal', startDay, endDay];
        const vec = await embedText(`${title}\n${body}\n${tags.join(' ')}`);

        await db.query(
            `INSERT INTO tri_memory_entries(owner_email, title, body, category, scope, priority, tags, source, pinned, use_in_mentor, embedding)
             VALUES($1, $2, $3, 'estrategia', 'geral', 'high', $4, $5, FALSE, TRUE, $6)`,
            [owner, title, body, tags, weeklySource, vec ? JSON.stringify(vec) : null]
        );
        await db.query(
            'DELETE FROM tri_memory_entries WHERE owner_email=$1 AND id=ANY($2::uuid[])',
            [owner, batch.map(r => r.id)]
        );
    } catch (err) {
        console.error('[MentorRollover] Falha na consolidação semanal:', err?.message);
    }
};

export const createDailyRollover = ({ db, summarizeDay }) => {
    const inflight = new Map();

    const execute = async (owner) => {
        const today = getSaoPauloDate();
        const hasOld = await db.query(
            `SELECT 1 FROM tri_mentor_messages
             WHERE owner_email=$1 AND to_char(created_at AT TIME ZONE '${SAO_PAULO_TZ}', 'YYYY-MM-DD') < $2
             LIMIT 1`,
            [owner, today]
        );
        if (!hasOld.rowCount) return { archivedDays: 0, deletedCount: 0 };

        const pending = await db.query(
            `SELECT 1 FROM tri_mentor_requests
             WHERE owner_email=$1 AND status='pending' AND created_at > now() - interval '2 minutes'
             LIMIT 1`,
            [owner]
        );
        if (pending.rowCount) return { archivedDays: 0, deletedCount: 0 };

        const oldRows = (await db.query(
            `SELECT id, role, body, to_char(created_at AT TIME ZONE '${SAO_PAULO_TZ}', 'YYYY-MM-DD') AS day_str
             FROM tri_mentor_messages
             WHERE owner_email=$1 AND to_char(created_at AT TIME ZONE '${SAO_PAULO_TZ}', 'YYYY-MM-DD') < $2
             ORDER BY id ASC`,
            [owner, today]
        )).rows;

        if (!oldRows.length) return { archivedDays: 0, deletedCount: 0 };

        const byDay = new Map();
        for (const row of oldRows) {
            if (!byDay.has(row.day_str)) byDay.set(row.day_str, []);
            byDay.get(row.day_str).push(row);
        }

        let archivedDays = 0;
        for (const [dayStr, dayMessages] of byDay.entries()) {
            const hasUserMsg = dayMessages.some(m => m.role === 'user' && String(m.body || '').trim());
            if (!hasUserMsg) continue;

            const sourceKey = `daily_rollover:${dayStr}`;
            const already = await db.query(
                'SELECT 1 FROM tri_memory_entries WHERE owner_email=$1 AND source=$2 LIMIT 1',
                [owner, sourceKey]
            );
            if (already.rowCount) continue;

            let summary = null;
            if (typeof summarizeDay === 'function') {
                try {
                    summary = await summarizeDay({ dayStr, messages: dayMessages });
                } catch (err) {
                    console.error('[MentorRollover] Falha ao resumir dia via IA, usando fallback:', err?.message);
                }
            }
            if (!summary?.body) summary = buildFallbackSummary(dayStr, dayMessages);

            const dateBr = formatDateBr(dayStr);
            const title = String(summary.title || `Contexto do dia ${dateBr}`).trim().slice(0, 160);
            const body = String(summary.body).trim().slice(0, 6000);
            const extraTags = Array.isArray(summary.tags)
                ? summary.tags.map(t => String(t).trim().toLowerCase().slice(0, 40)).filter(Boolean)
                : [];
            const tags = [...new Set(['resumo-diario', dayStr, ...extraTags])].slice(0, 10);

            const vec = await embedText(`${title}\n${body}\n${tags.join(' ')}`);
            await db.query(
                `INSERT INTO tri_memory_entries(owner_email, title, body, category, scope, priority, tags, source, pinned, use_in_mentor, embedding)
                 VALUES($1, $2, $3, 'contexto', 'geral', 'normal', $4, $5, FALSE, TRUE, $6)`,
                [owner, title, body, tags, sourceKey, vec ? JSON.stringify(vec) : null]
            );
            archivedDays++;
        }

        const del = await db.query(
            `DELETE FROM tri_mentor_messages
             WHERE owner_email=$1 AND to_char(created_at AT TIME ZONE '${SAO_PAULO_TZ}', 'YYYY-MM-DD') < $2`,
            [owner, today]
        );

        await consolidateOldDailySummaries(db, owner, summarizeDay);
        return { archivedDays, deletedCount: del.rowCount || 0 };
    };

    const run = (owner) => {
        if (!owner) return Promise.resolve({ archivedDays: 0, deletedCount: 0 });
        if (inflight.has(owner)) return inflight.get(owner);
        const promise = execute(owner)
            .catch((err) => {
                console.error('[MentorRollover] Erro no rollover diário:', err?.message);
                return { archivedDays: 0, deletedCount: 0 };
            })
            .finally(() => inflight.delete(owner));
        inflight.set(owner, promise);
        return promise;
    };

    return { run };
};
