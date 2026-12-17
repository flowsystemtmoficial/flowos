import { randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { mentorFocus } from './catalog.js';
export const mentorId = value => {
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value || '')) throw new Error('Conversa inválida.'); return value;
};
export const createMentorStorage = (db, { onBeforeMessages } = {}) => {
    let migration;
    const ready = () => migration ??= readFile(new URL('../../scripts/migrations/triforce_mentor.sql', import.meta.url), 'utf8').then(sql => db.query(sql)).catch(error => { migration = null; throw error; });
    const masterSession = async owner => {
        const existing = (await db.query('SELECT * FROM tri_mentor_sessions WHERE owner_email=$1 ORDER BY updated_at DESC LIMIT 1', [owner])).rows[0];
        if (existing) return existing;
        return (await db.query("INSERT INTO tri_mentor_sessions(id,owner_email,title,focus) VALUES($1,$2,'Mentor Supremo Triforce','geral') RETURNING *", [randomUUID(), owner])).rows[0];
    };
    const session = async (owner, id) => {
        if (!id || id === 'supremo') return masterSession(owner);
        const row = (await db.query('SELECT * FROM tri_mentor_sessions WHERE id=$1 AND owner_email=$2', [mentorId(id), owner])).rows[0];
        if (!row) return masterSession(owner);
        return row;
    };
    const sessions = async owner => [await masterSession(owner)];
    const create = async owner => masterSession(owner);
    const messages = async (owner, args = {}) => {
        if (!args.before && typeof onBeforeMessages === 'function') {
            await onBeforeMessages(owner);
        }
        const master = await masterSession(owner);
        if (args.before && !/^\d{1,18}$/.test(String(args.before))) throw new Error('Página inválida.');
        const rows = (await db.query(`SELECT m.id,m.role,m.body,m.sources,m.coverage,m.created_at,
   CASE WHEN m.created_at>now()-interval '2 years' THEN m.research ELSE NULL END AS research,
   CASE WHEN r.status='pending' AND r.created_at<now()-interval '2 minutes' THEN 'uncertain' ELSE r.status END AS request_status
   FROM tri_mentor_messages m JOIN tri_mentor_requests r ON r.id=m.request_id
   WHERE m.owner_email=$1 AND ($2::bigint IS NULL OR m.id<$2::bigint) ORDER BY m.id DESC LIMIT 81`, [owner, args.before || null])).rows;
        return { sessionId: master.id, messages: rows.slice(0, 80).reverse(), previous: rows.length > 80 ? rows[79].id : null };
    };
    const remove = async (owner) => {
        if ((await db.query("SELECT 1 FROM tri_mentor_requests WHERE owner_email=$1 AND status='pending' AND created_at>now()-interval '2 minutes' LIMIT 1", [owner])).rowCount) throw new Error('Aguarde a resposta em andamento antes de limpar.');
        await db.query('DELETE FROM tri_mentor_sessions WHERE owner_email=$1', [owner]); return { success: true };
    };
    // Apaga mensagens específicas (edição de pergunta: remove a pergunta antiga e tudo que veio depois dela).
    const removeMessages = async (owner, args = {}) => {
        const ids = [...new Set((Array.isArray(args.ids) ? args.ids : []).map(String))];
        if (!ids.length || ids.length > 500 || ids.some(id => !/^\d{1,18}$/.test(id))) throw new Error('Mensagens inválidas.');
        if ((await db.query("SELECT 1 FROM tri_mentor_requests WHERE owner_email=$1 AND status='pending' AND created_at>now()-interval '2 minutes' LIMIT 1", [owner])).rowCount) throw new Error('Aguarde a resposta em andamento antes de editar.');
        const res = await db.query('DELETE FROM tri_mentor_messages WHERE owner_email=$1 AND id=ANY($2::bigint[])', [owner, ids]);
        return { success: true, deleted: res.rowCount };
    };
    return { ready, session, masterSession, sessions, create, messages, remove, removeMessages };
};
