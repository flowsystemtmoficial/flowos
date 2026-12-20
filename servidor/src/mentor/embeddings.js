// text-embedding-004 foi descontinuado na API do Gemini (404). O gemini-embedding-001 gera 3072 dims por padrão;
// fixamos 768 para manter o tamanho dos vetores já gravados em tri_memory_entries (cosseno exige tamanhos iguais).
const DEFAULT_EMBED_MODEL = 'gemini-embedding-001';
const EMBED_DIMENSIONS = 768;

export const embedText = async (text, env = process.env) => {
    const clean = String(text || '').trim().slice(0, 8000);
    if (!clean || !env.GEMINI_API_KEY) return null;
    try {
        const { GoogleGenAI } = await import('@google/genai');
        const client = new GoogleGenAI({ apiKey: env.GEMINI_API_KEY });
        const model = env.TRIFORCE_EMBEDDING_MODEL || DEFAULT_EMBED_MODEL;
        const res = await client.models.embedContent({
            model,
            contents: clean,
            config: { outputDimensionality: EMBED_DIMENSIONS },
        });
        const values = res?.embedding?.values || res?.embeddings?.[0]?.values;
        return Array.isArray(values) && values.length ? values : null;
    } catch (err) {
        console.error('[MentorEmbeddings] Falha ao gerar embedding:', err?.message);
        return null;
    }
};

export const cosineSimilarity = (a, b) => {
    if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length || !a.length) return 0;
    let dot = 0, normA = 0, normB = 0;
    for (let i = 0; i < a.length; i++) {
        const va = Number(a[i]) || 0;
        const vb = Number(b[i]) || 0;
        dot += va * vb;
        normA += va * va;
        normB += vb * vb;
    }
    const denom = Math.sqrt(normA) * Math.sqrt(normB);
    return denom > 0 ? dot / denom : 0;
};

export const ensureMemoryEmbeddings = async (db, owner, limit = 5) => {
    try {
        const rows = (await db.query(
            'SELECT id, title, body, tags FROM tri_memory_entries WHERE owner_email=$1 AND embedding IS NULL ORDER BY updated_at DESC LIMIT $2',
            [owner, limit]
        )).rows;
        for (const row of rows) {
            const vec = await embedText(`${row.title}\n${row.body}\n${(row.tags || []).join(' ')}`);
            if (vec) {
                await db.query('UPDATE tri_memory_entries SET embedding=$1 WHERE id=$2', [JSON.stringify(vec), row.id]);
            }
        }
    } catch (err) {
        console.error('[MentorEmbeddings] Falha no backfill de embeddings:', err?.message);
    }
};
