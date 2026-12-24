// Uma sessão por aparelho: web e app ficam logados ao mesmo tempo. Guarda só o hash do
// refresh token. `password_ref` amarra a sessão à senha atual: qualquer troca de senha (por
// qualquer rota) invalida as sessões antigas sem precisar apagá-las uma a uma.
import crypto from 'node:crypto';

const MAX_SESSIONS_PER_USER = 20;

const SCHEMA = `
CREATE TABLE IF NOT EXISTS auth_sessions (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  token_hash TEXT NOT NULL UNIQUE,
  password_ref TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_used_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS auth_sessions_user_idx ON auth_sessions (user_id, last_used_at DESC);
`;

const sha = (value) => crypto.createHash('sha256').update(String(value || '')).digest('hex');

export function createSessionStore(db) {
  let ready = null;
  const ensure = () => {
    ready ||= db.query(SCHEMA).catch((err) => {
      ready = null;
      throw err;
    });
    return ready;
  };

  return {
    newId: () => crypto.randomUUID(),

    async create(id, user, refreshToken) {
      await ensure();
      await db.query(
        'INSERT INTO auth_sessions (id, user_id, token_hash, password_ref) VALUES ($1, $2, $3, $4)',
        [id, String(user.id), sha(refreshToken), sha(user.password_hash)],
      );
      // Refresh token vale 30 dias: o que passou disso sem uso não volta mais.
      await db.query(
        `DELETE FROM auth_sessions WHERE user_id = $1 AND (
           last_used_at < NOW() - INTERVAL '31 days' OR id NOT IN (
             SELECT id FROM auth_sessions WHERE user_id = $1 ORDER BY last_used_at DESC LIMIT ${MAX_SESSIONS_PER_USER}))`,
        [String(user.id)],
      );
    },

    /** Sessão dona deste refresh token, se a senha não mudou desde então. */
    async find(user, refreshToken) {
      await ensure();
      const res = await db.query(
        'SELECT id FROM auth_sessions WHERE user_id = $1 AND token_hash = $2 AND password_ref = $3 LIMIT 1',
        [String(user.id), sha(refreshToken), sha(user.password_hash)],
      );
      return res.rows[0]?.id || null;
    },

    async rotate(id, oldToken, newToken) {
      const res = await db.query(
        'UPDATE auth_sessions SET token_hash = $3, last_used_at = NOW() WHERE id = $1 AND token_hash = $2',
        [id, sha(oldToken), sha(newToken)],
      );
      return res.rowCount > 0;
    },

    /** Quem trocou a própria senha continua logado no aparelho em que está. */
    async keep(id, passwordHash) {
      await ensure();
      await db.query('UPDATE auth_sessions SET password_ref = $2 WHERE id = $1', [id, sha(passwordHash)]);
    },

    async remove(id) {
      await ensure();
      await db.query('DELETE FROM auth_sessions WHERE id = $1', [id]);
    },
  };
}
