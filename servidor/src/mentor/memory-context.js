import { sanitizeMentorData } from './catalog.js';
import { cosineSimilarity, embedText, ensureMemoryEmbeddings } from './embeddings.js';

const PRIORITY_BONUS = { critical: 1.6, high: 0.9, normal: 0.2, low: 0 };

export const selectMemoryContext = async (db, owner, question, focus = 'geral') => {
    const filter = "owner_email=$1 AND use_in_mentor=true AND ($3='geral' OR scope IN ('geral',$3))";
    const total = (await db.query(
        `SELECT count(*)::int AS n FROM tri_memory_entries WHERE ${filter.replaceAll('$3', '$2')}`,
        [owner, focus]
    )).rows[0].n;

    const cleanQ = String(question || '').slice(0, 1500);
    const [rowsResult, queryVec] = await Promise.all([
        db.query(
            `SELECT id, title, body, category, scope, priority, tags, source, pinned, updated_at, embedding,
                    (to_tsvector('portuguese', title || ' ' || body || ' ' || array_to_string(tags, ' ')) @@ websearch_to_tsquery('portuguese', $2)) AS lexical_hit
             FROM tri_memory_entries
             WHERE ${filter}
             ORDER BY pinned DESC, CASE priority WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'normal' THEN 2 ELSE 3 END, updated_at DESC
             LIMIT 120`,
            [owner, cleanQ, focus]
        ),
        embedText(cleanQ),
    ]);

    const hasMissingEmbeddings = rowsResult.rows.some(r => !r.embedding);
    if (hasMissingEmbeddings) {
        void ensureMemoryEmbeddings(db, owner, 5);
    }

    const nowMs = Date.now();
    const scored = rowsResult.rows.map(row => {
        const sim = (queryVec && Array.isArray(row.embedding)) ? Math.max(0, cosineSimilarity(queryVec, row.embedding)) : 0;
        const ageDays = Math.max(0, (nowMs - new Date(row.updated_at).getTime()) / 86400000);
        const recency = Math.max(0, 0.35 - Math.min(ageDays, 60) * 0.005);
        const score = (row.pinned ? 2.2 : 0)
            + (PRIORITY_BONUS[row.priority] ?? 0.2)
            + (row.lexical_hit ? 1.1 : 0)
            + (sim * 3.2)
            + recency;
        return { row, score };
    });

    scored.sort((a, b) => b.score - a.score);

    const records = [];
    let remaining = 32000;
    for (const { row } of scored.slice(0, 25)) {
        const { embedding: _emb, lexical_hit: _hit, ...cleanRow } = row;
        if (typeof cleanRow.body === 'string' && cleanRow.body.length > 3500) {
            cleanRow.body = `${cleanRow.body.slice(0, 3497)}...`;
        }
        const data = sanitizeMentorData(cleanRow);
        const size = JSON.stringify(data).length;
        if (size > remaining) continue;
        records.push({
            source: 'tri_memory_entries',
            label: 'Memória do Triforce',
            route: '/alinhamento/memoria',
            data,
        });
        remaining -= size;
    }

    return {
        records,
        coverage: {
            source: 'tri_memory_entries',
            label: 'Memória do Triforce',
            available: true,
            total,
            selected: records.length,
        },
    };
};
