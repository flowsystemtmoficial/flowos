import jwt from 'jsonwebtoken';
import { pool } from '../db.js';
import { fitflowPool } from '../db_fitflow.js';

const CT_ADMIN_ROLE = /^(admin|fitflow_admin|owner|dono)$/i;
const PLATFORM_ADMIN_ROLES = ['flowos_admin', 'alinhamento_admin'];

const forbidden = message => Object.assign(new Error(message), { statusCode: 403 });

// Dono do Triforce/plataforma: mesmos papéis exigidos pelo login do app, no papel primário
// ou em acesso extra. `requireOwner` (alinhamento) só autentica, então não serve aqui.
const isPlatformAdmin = async claims => {
  const { rows } = await pool.query(
    `SELECT 1
       FROM auth_users u
      WHERE (u.id::text = $1 OR ($1::text IS NULL AND lower(u.email) = lower($2)))
        AND u.active IS NOT FALSE
        AND (u.role = ANY($3) OR EXISTS (
          SELECT 1 FROM user_app_access a
           WHERE a.user_id = u.id AND a.app IN ('flowos', 'alinhamento') AND a.role = ANY($3)))
      LIMIT 1`,
    [claims.sub ? String(claims.sub) : null, claims.email, PLATFORM_ADMIN_ROLES],
  );
  return rows.length > 0;
};

export const requireFitflowAdmin = async req => {
  const token = req.headers.authorization?.replace(/^Bearer\s+/i, '') || req.body?.args?.token || req.body?.token;
  if (!token) throw Object.assign(new Error('Entre novamente na sua conta.'), { statusCode: 401 });
  if (!process.env.JWT_SECRET) throw Object.assign(new Error('Autenticação da recepção indisponível: configure JWT_SECRET no servidor.'), { statusCode: 503 });
  let claims;
  try { claims = jwt.verify(token, process.env.JWT_SECRET, { algorithms: ['HS256'] }); }
  catch { throw Object.assign(new Error('Sessão inválida.'), { statusCode: 401 }); }
  if (!claims.email) throw Object.assign(new Error('Sessão inválida.'), { statusCode: 401 });
  const appContext = (req.body?.args?.appContext || req.body?.appContext || req.headers?.['x-app-context'] || '').toString().toLowerCase();
  const app = appContext === 'triforce' ? 'triforce' : 'fitflow';
  const { rows } = await fitflowPool.query('SELECT id, email, role, organization_id FROM users WHERE lower(email)=lower($1)', [claims.email]);
  const ctAdmin = rows.find(row => CT_ADMIN_ROLE.test(row.role) && row.organization_id);

  // O contexto Triforce é só do dono; o FitFlow aceita o admin do CT ou o admin da plataforma.
  if (app === 'triforce' || !ctAdmin) {
    if (!await isPlatformAdmin(claims)) {
      throw forbidden(app === 'triforce' ? 'Acesso restrito ao dono do Triforce.' : 'Acesso restrito ao administrador do CT.');
    }
  }

  // A ordem abaixo mantém os canais já conectados, que são chaveados por organização.
  let user = ctAdmin || rows.find(row => row.organization_id);
  if (!user) {
    const orgRes = await fitflowPool.query('SELECT id FROM organizations ORDER BY created_at ASC LIMIT 1');
    if (orgRes.rows[0]) user = { organization_id: orgRes.rows[0].id, email: claims.email };
  }
  if (!user) throw forbidden('Nenhum CT cadastrado para esta conta.');
  return { app, organizationId: user.organization_id, actor: user.email };
};
