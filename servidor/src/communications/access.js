import jwt from 'jsonwebtoken';
import { fitflowPool } from '../db_fitflow.js';

export const requireFitflowAdmin = async req => {
  const token = req.headers.authorization?.replace(/^Bearer\s+/i, '') || req.body?.args?.token || req.body?.token;
  if (!token) throw Object.assign(new Error('Entre novamente na sua conta.'), { statusCode: 401 });
  if (!process.env.JWT_SECRET) throw Object.assign(new Error('Autenticação da recepção indisponível: configure JWT_SECRET no servidor.'), { statusCode: 503 });
  let claims;
  try { claims = jwt.verify(token, process.env.JWT_SECRET, { algorithms: ['HS256'] }); }
  catch { throw Object.assign(new Error('Sessão inválida.'), { statusCode: 401 }); }
  if (!claims.email) throw Object.assign(new Error('Sessão inválida.'), { statusCode: 401 });
  const { rows } = await fitflowPool.query('SELECT id, email, role, organization_id FROM users WHERE lower(email)=lower($1)', [claims.email]);
  let user = rows.find(row => /^(admin|fitflow_admin|owner|dono)$/i.test(row.role) && row.organization_id);
  if (!user && rows.length > 0) {
    user = rows.find(row => row.organization_id);
  }
  if (!user) {
    const orgRes = await fitflowPool.query("SELECT id FROM organizations ORDER BY created_at ASC LIMIT 1");
    if (orgRes.rows[0]) {
      user = { organization_id: orgRes.rows[0].id, email: claims.email };
    }
  }
  if (!user || !user.organization_id) throw Object.assign(new Error('Acesso restrito ao administrador do CT.'), { statusCode: 403 });
  const appContext = (req.body?.args?.appContext || req.body?.appContext || req.headers?.['x-app-context'] || '').toString().toLowerCase();
  const app = appContext === 'triforce' ? 'triforce' : 'fitflow';
  return { app, organizationId: user.organization_id, actor: user.email };
};
