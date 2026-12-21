// Login, cadastro da revenda, perfil, administradores, convites e onboarding.
import bcrypt from 'bcrypt';
import crypto from 'crypto';
import jwt from 'jsonwebtoken';
import { autoPool } from '../../db_auto.js';
import { pool } from '../../db.js';
import { JWT_SECRET } from '../convex_emu_core.js';
import { sendEmail } from '../../email.js';
import { linkAutoflowUser } from '../../lib/autoflow_user_link.js';
import {
  autoRow, getAutoflowUser, requireAgency, agencyOf, adminOf, findOwned, buildSet, fileUrl, resolveAgencyBySlug, ruleError,
} from './helpers.js';

const AGENCY_COLUMNS = {
  name: 'name', ownerName: 'owner_name', phone: 'phone', whatsapp: 'whatsapp', description: 'description',
  logoUrl: 'logo_url', primaryColor: 'primary_color', secondaryColor: 'secondary_color', address: 'address',
  email: 'email', instagram: 'instagram', bannerUrl: 'banner_url',
};
const INVITE_INVALID = 'Convite inválido ou expirado.';

const agencyRow = (req, row) => (row ? { ...autoRow(row), bannerImageUrl: fileUrl(req, row.banner_url) } : null);
const userRow = (req, row) => ({
  _id: row.id, email: row.email, name: row.name, role: row.role, agencyId: row.agency_id,
  avatarUrl: fileUrl(req, row.avatar_url), createdAt: row.created_at?.getTime?.() ?? null,
});

function signToken(authId, email) {
  return jwt.sign({ sub: authId, email, role: 'autoflow_admin', app: 'autoflow' }, JWT_SECRET, { expiresIn: '24h' });
}

async function findInvitation(token) {
  const res = await autoPool.query(
    `SELECT i.*, a.name AS agency_name, a.slug AS agency_slug FROM auto_invitations i
     JOIN auto_agencies a ON a.id = i.agency_id
     WHERE i.token = $1 AND i.status = 'pending' AND i.expires_at > NOW()`,
    [String(token || '').trim()]
  );
  return res.rows[0] || null;
}

async function sendInviteEmail(email, token) {
  const appUrl = process.env.AUTOFLOW_APP_URL?.replace(/\/$/, '');
  const link = appUrl ? `<p><a href="${appUrl}/#/autoflow/convite?token=${token}">Aceitar convite</a></p>` : '';
  await sendEmail({
    to: email,
    subject: 'Convite para administrar uma revenda no AutoFlow',
    html: `<p>Você foi convidado para administrar uma revenda no AutoFlow.</p>${link}`
      + `<p>Ou abra o app, toque em "Tenho um convite" e informe o código:</p><p><strong>${token}</strong></p>`
      + '<p>O convite vale por 24 horas.</p>',
  });
}

// O e-mail pode falhar; o código continua disponível para copiar na tela.
const trySendInvite = (email, token) => sendInviteEmail(email, token)
  .catch((err) => console.error('[AutoFlow] Erro ao enviar convite:', err.message));

async function setRole(userEmail, role) {
  const appRole = role === 'admin' ? 'autoflow_admin' : 'autoflow_employee';
  const res = await pool.query('SELECT id FROM auth_users WHERE email = $1 LIMIT 1', [userEmail]);
  if (!res.rows[0]) return;
  await pool.query("UPDATE user_app_access SET role = $1 WHERE user_id = $2 AND app = 'autoflow'", [appRole, res.rows[0].id]);
  await pool.query("UPDATE auth_users SET role = $1 WHERE id = $2 AND role IN ('autoflow_admin', 'autoflow_employee')", [appRole, res.rows[0].id]);
}

export const accountQueries = {
  'api:getUserContext': async (req) => {
    const user = await getAutoflowUser(req);
    if (!user) return { isAuthenticated: false };
    return {
      isAuthenticated: true,
      user: { _id: user.id, email: user.email, name: user.name, role: user.role, agencyId: user.agency_id },
    };
  },

  // Prefixo 'autoflow:' pra não colidir com 'auth:me' do FitFlow.
  'autoflow:me': async (req) => {
    const user = await getAutoflowUser(req);
    return user ? userRow(req, user) : null;
  },

  'agencies:getMine': async (req) => {
    const agencyId = await agencyOf(req);
    const res = await autoPool.query('SELECT * FROM auto_agencies WHERE id = $1', [agencyId]);
    return agencyRow(req, res.rows[0]);
  },

  // Usuário, revenda e se o primeiro admin ainda precisa passar pelo onboarding.
  'autoflow:profile': async (req) => {
    const user = await getAutoflowUser(req);
    const agencyId = requireAgency(user);
    const res = await autoPool.query(
      `SELECT a.*, EXISTS (SELECT 1 FROM auto_vehicles v WHERE v.agency_id = a.id) AS has_vehicles
       FROM auto_agencies a WHERE a.id = $1`,
      [agencyId]
    );
    const { has_vehicles: hasVehicles, ...agency } = res.rows[0];
    return {
      user: userRow(req, user),
      agency: agencyRow(req, agency),
      showOnboarding: user.role === 'admin' && !agency.onboarding_done && !hasVehicles,
    };
  },

  'autoflow:admins': async (req) => {
    const agencyId = await adminOf(req);
    const [users, invitations] = await Promise.all([
      autoPool.query('SELECT * FROM auto_users WHERE agency_id = $1 ORDER BY created_at DESC', [agencyId]),
      autoPool.query(
        "SELECT * FROM auto_invitations WHERE agency_id = $1 AND status = 'pending' AND role = 'admin' ORDER BY created_at DESC",
        [agencyId]
      ),
    ]);
    const mapped = users.rows.map((row) => userRow(req, row));
    return {
      admins: mapped.filter((u) => u.role === 'admin'),
      promotable: mapped.filter((u) => u.role !== 'admin'),
      invitations: invitations.rows.map(autoRow),
    };
  },

  // Pública: quem tem o código do convite vê para qual revenda é.
  'autoflow:invitation': async (req, args) => {
    const invitation = await findInvitation(args.token);
    if (!invitation) return null;
    const existing = await pool.query('SELECT 1 FROM auth_users WHERE email = $1 LIMIT 1', [invitation.email]);
    return { email: invitation.email, agencyName: invitation.agency_name, hasAccount: existing.rows.length > 0 };
  },
};

export const accountMutations = {
  // Nome namespaced de propósito: 'auth:login' já é do FitFlow e uma chave
  // repetida aqui sobrescreveria o handler dele (incidente de 2026-09-24).
  'autoflow:login': async (req, args) => {
    const { email, password } = args;
    const normalizedEmail = String(email || '').toLowerCase().trim();
    const subdomain = args.subdomain || req.headers['x-org-slug'] || null;
    const isAutoflowMain = !subdomain || subdomain === 'autoflow';

    const authRes = await pool.query('SELECT * FROM auth_users WHERE email = $1 LIMIT 1', [normalizedEmail]);
    if (authRes.rows.length === 0) throw ruleError('Usuário ou senha incorretos.');
    const authUser = authRes.rows[0];
    if (!(await bcrypt.compare(password, authUser.password_hash))) throw ruleError('Usuário ou senha incorretos.');

    let agency = null;
    if (!isAutoflowMain) {
      agency = await resolveAgencyBySlug(subdomain);
      if (!agency) throw ruleError('Revenda não encontrada.');
    }

    const localRes = await autoPool.query(
      agency ? 'SELECT * FROM auto_users WHERE email = $1 AND agency_id = $2' : 'SELECT * FROM auto_users WHERE email = $1',
      agency ? [normalizedEmail, agency.id] : [normalizedEmail]
    );
    let localUser = localRes.rows[0];

    if (!localUser) {
      if (authUser.role !== 'flowos_admin') throw ruleError('Sua conta não possui permissão para acessar o AutoFlow.', 403);
      const insertRes = await autoPool.query(
        `INSERT INTO auto_users (token_identifier, name, email, role, agency_id)
         VALUES ($1, $2, $3, 'admin', $4) RETURNING *`,
        [authUser.id.toString(), authUser.username || normalizedEmail.split('@')[0], normalizedEmail, agency?.id || null]
      );
      localUser = insertRes.rows[0];
    }

    const token = jwt.sign(
      { sub: authUser.id, email: authUser.email, role: authUser.role, app: 'autoflow' },
      JWT_SECRET,
      { expiresIn: '24h' }
    );
    return { token, user: userRow(req, localUser) };
  },

  // Cria uma nova revenda (agência) e seu usuário administrador.
  'auth:registerAgencyOwner': async (req, args) => {
    const { name, email, phone, password, agencyName, subdomain } = args;
    const normalizedEmail = String(email).toLowerCase().trim();
    const normalizedSlug = String(subdomain).toLowerCase().trim();

    const existingAuth = await pool.query('SELECT 1 FROM auth_users WHERE email = $1 LIMIT 1', [normalizedEmail]);
    if (existingAuth.rows.length > 0) throw ruleError('Este e-mail já está cadastrado.');
    if (await resolveAgencyBySlug(normalizedSlug)) throw ruleError('Este subdomínio já está em uso.');

    const agencyRes = await autoPool.query(
      `INSERT INTO auto_agencies (name, slug, owner_name, phone, status)
       VALUES ($1, $2, $3, $4, 'active') RETURNING *`,
      [agencyName, normalizedSlug, name, phone]
    );
    const agency = agencyRes.rows[0];

    const passwordHash = await bcrypt.hash(password, 12);
    const authRes = await pool.query(
      `INSERT INTO auth_users (username, email, password_hash, role, app, active, created_at, updated_at)
       VALUES ($1, $2, $3, 'autoflow_admin', 'autoflow', true, NOW(), NOW()) RETURNING id`,
      [normalizedEmail.split('@')[0], normalizedEmail, passwordHash]
    );
    const authId = authRes.rows[0].id;

    const userRes = await autoPool.query(
      `INSERT INTO auto_users (token_identifier, name, email, role, agency_id)
       VALUES ($1, $2, $3, 'admin', $4) RETURNING *`,
      [authId.toString(), name, normalizedEmail, agency.id]
    );

    await pool.query(
      `INSERT INTO user_app_access (user_id, app, role, organization_slug, created_at)
       VALUES ($1, 'autoflow', 'auto_admin', $2, NOW())`,
      [authId, normalizedSlug]
    );

    return { token: signToken(authId, normalizedEmail), user: userRow(req, userRes.rows[0]) };
  },

  'agencies:update': async (req, args) => {
    const agencyId = await adminOf(req);
    if (args.name !== undefined && !String(args.name).trim()) throw ruleError('Nome da revenda é obrigatório.');
    const { sets, params } = buildSet(args, AGENCY_COLUMNS);
    if (sets.length === 0) return { updated: false };
    params.push(agencyId);
    await autoPool.query(`UPDATE auto_agencies SET ${sets.join(', ')} WHERE id = $${params.length}`, params);
    return { updated: true };
  },

  'autoflow:updateProfile': async (req, args) => {
    const user = await getAutoflowUser(req);
    requireAgency(user);
    if (args.name !== undefined && !String(args.name).trim()) throw ruleError('Informe seu nome.');
    const { sets, params } = buildSet(args, { name: 'name', avatar: 'avatar_url' });
    if (sets.length === 0) return { updated: false };
    params.push(user.email);
    await autoPool.query(`UPDATE auto_users SET ${sets.join(', ')} WHERE email = $${params.length}`, params);
    return { updated: true };
  },

  'autoflow:completeOnboarding': async (req) => {
    const agencyId = await adminOf(req);
    await autoPool.query('UPDATE auto_agencies SET onboarding_done = true WHERE id = $1', [agencyId]);
    return { updated: true };
  },

  'autoflow:inviteAdmin': async (req, args) => {
    const agencyId = await adminOf(req);
    const email = String(args.email || '').trim().toLowerCase();
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw ruleError('Informe um e-mail válido.');
    const existing = await autoPool.query('SELECT agency_id FROM auto_users WHERE email = $1', [email]);
    if (existing.rows[0]) {
      throw ruleError(existing.rows[0].agency_id === agencyId
        ? 'Este e-mail já pertence à revenda. Use a opção de promover.'
        : 'Este e-mail já está vinculado a outra revenda.');
    }
    await autoPool.query("UPDATE auto_invitations SET status = 'revoked' WHERE email = $1 AND agency_id = $2 AND status = 'pending'", [email, agencyId]);
    const token = crypto.randomBytes(24).toString('hex');
    await autoPool.query(
      `INSERT INTO auto_invitations (email, phone, token, role, agency_id, expires_at)
       VALUES ($1,$2,$3,'admin',$4, NOW() + INTERVAL '24 hours')`,
      [email, args.phone || null, token, agencyId]
    );
    await trySendInvite(email, token);
    return { token };
  },

  'autoflow:resendInvite': async (req, args) => {
    const agencyId = await adminOf(req);
    const invitation = await findOwned(autoPool, 'auto_invitations', args.id, agencyId, 'Convite não encontrado.');
    const token = crypto.randomBytes(24).toString('hex');
    await autoPool.query(
      "UPDATE auto_invitations SET token = $1, status = 'pending', expires_at = NOW() + INTERVAL '24 hours' WHERE id = $2",
      [token, invitation.id]
    );
    await trySendInvite(invitation.email, token);
    return { token };
  },

  'autoflow:revokeInvite': async (req, args) => {
    const agencyId = await adminOf(req);
    await autoPool.query("UPDATE auto_invitations SET status = 'revoked' WHERE id = $1 AND agency_id = $2", [args.id, agencyId]);
    return { revoked: true };
  },

  'autoflow:promoteAdmin': async (req, args) => {
    const agencyId = await adminOf(req);
    const target = await findOwned(autoPool, 'auto_users', args.userId, agencyId, 'Usuário não encontrado.');
    await autoPool.query("UPDATE auto_users SET role = 'admin' WHERE id = $1", [target.id]);
    await setRole(target.email, 'admin');
    return { updated: true };
  },

  // Tira o acesso à revenda. A conta FlowOS continua existindo.
  'autoflow:removeAdmin': async (req, args) => {
    const user = await getAutoflowUser(req);
    const agencyId = await adminOf(req);
    const target = await findOwned(autoPool, 'auto_users', args.userId, agencyId, 'Administrador não encontrado.');
    if (target.email === user.email) throw ruleError('Você não pode remover seu próprio acesso.');
    const count = await autoPool.query("SELECT COUNT(*)::int AS total FROM auto_users WHERE agency_id = $1 AND role = 'admin'", [agencyId]);
    if (target.role === 'admin' && count.rows[0].total <= 1) throw ruleError('Não é possível remover o último administrador.');
    await pool.query(
      "DELETE FROM user_app_access WHERE app = 'autoflow' AND user_id IN (SELECT id FROM auth_users WHERE email = $1)",
      [target.email]
    );
    await autoPool.query('DELETE FROM auto_users WHERE id = $1', [target.id]);
    return { removed: true };
  },

  // Primeiro acesso pelo convite. Quem já tem conta FlowOS confirma a própria senha.
  'autoflow:acceptInvite': async (req, args) => {
    const invitation = await findInvitation(args.token);
    if (!invitation) throw ruleError(INVITE_INVALID);
    const password = String(args.password || '');
    if (password.length < 6) throw ruleError('A senha deve ter no mínimo 6 caracteres.');

    const found = await pool.query('SELECT id, username, email, password_hash FROM auth_users WHERE email = $1 LIMIT 1', [invitation.email]);
    let authUser = found.rows[0];
    if (authUser) {
      if (!(await bcrypt.compare(password, authUser.password_hash))) throw ruleError('Senha incorreta para a conta deste e-mail.');
    } else {
      const res = await pool.query(
        `INSERT INTO auth_users (username, email, password_hash, role, app, active, created_at, updated_at)
         VALUES ($1, $1, $2, 'autoflow_admin', 'autoflow', true, NOW(), NOW()) RETURNING id, username, email`,
        [invitation.email, await bcrypt.hash(password, 12)]
      );
      authUser = res.rows[0];
    }

    await linkAutoflowUser({
      pool,
      autoPool,
      authUser,
      role: 'autoflow_admin',
      agency: { id: invitation.agency_id, slug: invitation.agency_slug, name: invitation.agency_name },
    });
    if (String(args.name || '').trim()) {
      await autoPool.query('UPDATE auto_users SET name = $1 WHERE email = $2', [String(args.name).trim(), invitation.email]);
    }
    await autoPool.query("UPDATE auto_invitations SET status = 'accepted' WHERE id = $1", [invitation.id]);
    return { email: invitation.email };
  },
};
