// ============================================================
// auth.js — Sistema de Autenticação Próprio FlowOS
// Substitui o Firebase Auth
// ============================================================
//
// Rotas:
//   POST /auth/login        — autentica email + senha
//   POST /auth/register     — cria usuário (admin only)
//   POST /auth/refresh      — renova access token
//   GET  /auth/me           — retorna dados do usuário autenticado
//   POST /auth/change-password — altera senha do próprio usuário
// ============================================================

import express from 'express';
import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import { pool } from './db.js';
import { sendEmail } from './email.js';
import { grillPool } from './db_grill.js';
import { barberPool } from './db_barber.js';
import { fitflowPool } from './db_fitflow.js';
import { autoPool } from './db_auto.js';
import { isAutoflowRole, resolveAutoflowAgency, linkAutoflowUser } from './lib/autoflow_user_link.js';
import { isValidEmail } from './lib/email_validator.js';
import multer from 'multer';
import path from 'path';
import fs from 'fs';
import { JWT_SECRET, JWT_REFRESH_SECRET } from './jwt_secrets.js';
import { createSessionStore } from './auth_sessions.js';
import { listGrillWaiters } from './grill/staff_login.js';

// Configuração do Multer para upload de mídias de marca (logo e login_video)
const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    const uploadDir = 'public/uploads';
    if (!fs.existsSync(uploadDir)) {
      fs.mkdirSync(uploadDir, { recursive: true });
    }
    cb(null, uploadDir);
  },
  filename: (req, file, cb) => {
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
    cb(null, uniqueSuffix + path.extname(file.originalname));
  }
});

const upload = multer({
  storage: storage,
  limits: { fileSize: 100 * 1024 * 1024 } // limite de 100MB para aceitar vídeos curtos de login
});

const router = express.Router();

// JWT_SECRET / JWT_REFRESH_SECRET: ver jwt_secrets.js (sem fallback previsível).
const JWT_EXPIRES_IN = process.env.JWT_EXPIRES_IN || '24h';
const REFRESH_EXPIRES_IN = '30d';
const BCRYPT_ROUNDS = 12;

// ── Hierarquia de permissões ──────────────────────────────────────────────────
//
// flowos_admin → pode criar usuários em TODOS os apps
//
// barber_admin → pode criar:  barber, barber_receptionist
// grill_admin  → pode criar:  grill_garcom, grill_cozinheiro, grill_caixa
// tracker_admin → pode criar: tracker_user
//
const FLOWOS_ALL_CREATABLE = [
  'barber_admin', 'barber', 'barber_receptionist',
  'grill_admin', 'grill_garcom', 'grill_cozinheiro', 'grill_caixa',
  'tracker_admin', 'tracker_user',
  'fitflow_admin', 'fitflow_manager', 'fitflow_instructor', 'fitflow_user',
  'autoflow_admin', 'autoflow_employee',
  'bioflow_admin', 'bioflow',
  'conectaplay_admin', 'conectaplay',
  'corretorlink_admin', 'corretorlink',
  'imobgrowth_admin',
  'financeiro_admin',
  'cerebro_admin',
  'alinhamento_admin',
  'flowos_admin',
];

const CAN_CREATE = {
  flowos_admin: FLOWOS_ALL_CREATABLE,
  alinhamento_admin: FLOWOS_ALL_CREATABLE,
  barber_admin: ['barber', 'barber_receptionist'],
  grill_admin: ['grill_garcom', 'grill_cozinheiro', 'grill_caixa'],
  tracker_admin: ['tracker_user'],
  fitflow_admin: ['fitflow_manager', 'fitflow_instructor', 'fitflow_user'],
  autoflow_admin: ['autoflow_employee'],
  bioflow_admin: ['bioflow'],
};

// ── Quais roles podem acessar cada app (flavor) ───────────────────────────────
//
// flowos_admin pode acessar QUALQUER app.
// Cada flavor só aceita seus próprios roles.
//
const APP_ROLES = {
  flowos: ['flowos_admin'],
  barberflow: ['flowos_admin', 'barber_admin', 'barber', 'barber_receptionist'],
  grillflow: ['flowos_admin', 'grill_admin', 'grill_garcom', 'grill_cozinheiro', 'grill_caixa'],
  tracker: ['flowos_admin', 'tracker_admin', 'tracker_user'],
  fitflow: ['flowos_admin', 'fitflow_admin', 'fitflow_manager', 'fitflow_instructor', 'fitflow_user'],
  autoflow: ['flowos_admin', 'autoflow_admin', 'autoflow_employee'],
  bioflow: ['flowos_admin', 'alinhamento_admin', 'bioflow_admin', 'bioflow'],
  conectaplay: ['flowos_admin', 'alinhamento_admin', 'conectaplay_admin', 'conectaplay'],
  // imobgrowth_admin: clientes criados em Triforce > ImobGrowth > Clientes usam o app CorretorLink.
  corretorlink: ['flowos_admin', 'alinhamento_admin', 'corretorlink_admin', 'corretorlink', 'imobgrowth_admin'],
  imobgrowth: ['flowos_admin', 'alinhamento_admin', 'imobgrowth_admin', 'imobgrowth_corretor'],
  financeiro: ['flowos_admin', 'financeiro_admin'],
  cerebro: ['flowos_admin', 'cerebro_admin'],
  alinhamento: ['flowos_admin', 'alinhamento_admin'],
};

export { APP_ROLES };

const ORG_BYPASS_ROLES = new Set(['admin', 'flowos_admin', 'alinhamento_admin']);

/**
 * App web de restaurante (<slug>.fgaos.com.br) envia X-Org-Slug: só entra quem pertence àquela
 * organização (ou é admin da plataforma). Sem o header, o comportamento não muda.
 */
export function loginOrgMismatch(user, flavor, orgHeader) {
  const wanted = String(orgHeader || '').trim().toLowerCase();
  if (!wanted || flavor !== 'grillflow') return false;
  if (ORG_BYPASS_ROLES.has(user?.role)) return false;
  return String(user?.organization_slug || '').trim().toLowerCase() !== wanted;
}

const APP_PRODUCT = {
  flowos: 'FlowOS',
  barberflow: 'Agenda OS',
  grillflow: 'GrillFlow',
  fitflow: 'FitFlow',
  guardian: 'Sentinela GPS',
  tracker: 'Sentinela GPS',
  autoflow: 'AutoFlow',
  bioflow: 'BioFlow',
  conectaplay: 'ConectaPlay',
  corretorlink: 'CorretorLink',
  imobgrowth: 'ImobGrowth',
  financeiro: 'Financeiro',
  cerebro: 'Segundo Cérebro',
  alinhamento: 'Triforce',
};

function productLabel(app) {
  return APP_PRODUCT[app] || app || 'outro produto';
}

// Role → qual pool/banco de dados usar para salvar o usuário
const ROLE_APP = {
  flowos_admin: 'flowos',
  barber_admin: 'barberflow',
  barber: 'barberflow',
  barber_receptionist: 'barberflow',
  grill_admin: 'grillflow',
  grill_garcom: 'grillflow',
  grill_cozinheiro: 'grillflow',
  grill_caixa: 'grillflow',
  tracker_admin: 'tracker',
  tracker_user: 'tracker',
  fitflow_admin: 'fitflow',
  fitflow_manager: 'fitflow',
  fitflow_instructor: 'fitflow',
  fitflow_user: 'fitflow',
  autoflow_admin: 'autoflow',
  autoflow_employee: 'autoflow',
  bioflow_admin: 'bioflow',
  bioflow: 'bioflow',
  conectaplay_admin: 'conectaplay',
  conectaplay: 'conectaplay',
  corretorlink_admin: 'corretorlink',
  corretorlink: 'corretorlink',
  imobgrowth_admin: 'imobgrowth',
  imobgrowth_corretor: 'imobgrowth',
  financeiro_admin: 'financeiro',
  cerebro_admin: 'cerebro',
  alinhamento_admin: 'alinhamento',
};

// ── Helpers ───────────────────────────────────────────────────────────────────

const sessions = createSessionStore(pool);

/** Tokens de um aparelho novo; o `sid` no access token permite sair só deste aparelho. */
async function openSession(user, claims = user) {
  const sid = sessions.newId();
  const accessToken = signAccessToken(claims, sid);
  const refreshToken = signRefreshToken(user.id, claims.app);
  await sessions.create(sid, user, refreshToken);
  // Um login novo aposenta o token único anterior às sessões, como o login sempre fez.
  await pool.query('UPDATE auth_users SET last_login_at = NOW(), refresh_token = NULL WHERE id = $1', [user.id]);
  return { accessToken, refreshToken };
}

function signAccessToken(user, sid) {
  return jwt.sign(
    {
      sub: user.id,
      email: user.email,
      role: user.role,
      app: user.app,
      ...(sid && { sid }),
    },
    JWT_SECRET,
    { expiresIn: JWT_EXPIRES_IN }
  );
}

// `app` é o app em que a pessoa entrou: o refresh precisa dele para manter o papel do acesso extra.
function signRefreshToken(userId, app) {
  return jwt.sign(
    // jti: dois logins no mesmo segundo não podem gerar o mesmo token.
    { sub: userId, jti: sessions.newId(), ...(app && { app }) },
    JWT_REFRESH_SECRET,
    { expiresIn: REFRESH_EXPIRES_IN }
  );
}

// Middleware: verifica o access token
export function requireAuth(req, res, next) {
  const header = req.headers['authorization'];
  if (!header || !header.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Token não fornecido.' });
  }
  const token = header.substring(7);
  try {
    req.user = jwt.verify(token, JWT_SECRET);
    next();
  } catch (e) {
    return res.status(401).json({ error: 'Token inválido ou expirado.' });
  }
}

// Middleware: verifica se o role do usuário é permitido no app (flavor) informado
// Uso: router.post('/rota', requireAuth, requireApp('grillflow'), handler)
export function requireApp(flavor) {
  return (req, res, next) => {
    const userRole = req.user?.role;
    const allowed = APP_ROLES[flavor] ?? [];
    if (!userRole || !allowed.includes(userRole)) {
      return res.status(403).json({
        error: `Acesso negado. O perfil '${userRole}' não tem permissão para acessar o app '${flavor}'.`,
        code: 'ROLE_NOT_ALLOWED',
      });
    }
    next();
  };
}

// ── POST /auth/login ─────────────────────────────────────────────────────────────
// ── GET /auth/grill-staff — cards de garçom da tela de login (sem e-mail) ───────
router.get('/grill-staff', async (req, res) => {
  try {
    const waiters = await listGrillWaiters(req.query.org);
    res.json({ staff: waiters.map(({ id, nome, avatarUrl }) => ({ id, nome, avatarUrl })) });
  } catch (err) {
    console.error('[Auth] Erro ao listar garçons:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

router.post('/login', async (req, res) => {
  // Login pelo card do garçom: o app manda casa e funcionário, o e-mail é resolvido aqui.
  if (req.body.staffId && req.body.org) {
    try {
      const waiter = (await listGrillWaiters(req.body.org)).find((w) => w.id === String(req.body.staffId));
      if (!waiter) return res.status(401).json({ error: 'Garçom não encontrado ou sem acesso ao app.' });
      req.body.login = waiter.email;
    } catch (err) {
      console.error('[Auth] Erro no login por card:', err.message);
      return res.status(500).json({ error: 'Erro interno no servidor.' });
    }
  }
  // Aceita tanto 'login' (email ou username) quanto 'email' por compatibilidade
  const login = (req.body.login || req.body.email || '').trim().toLowerCase();
  const password = req.body.password;

  if (!login || !password) {
    return res.status(400).json({ error: 'Usuário/email e senha são obrigatórios.' });
  }

  try {
    // Busca por username OU email (o que o usuário digitou)
    const result = await pool.query(
      'SELECT * FROM auth_users WHERE (username = $1 OR email = $1) AND active = true LIMIT 1',
      [login]
    );

    if (result.rows.length === 0) {
      return res.status(401).json({ error: 'Usuário/email ou senha incorretos.' });
    }

    const user = result.rows[0];
    const passwordOk = await bcrypt.compare(password, user.password_hash);

    if (!passwordOk) {
      return res.status(401).json({ error: 'Email ou senha incorretos.' });
    }

    let requestedFlavor = req.headers['x-app-flavor'];
    if (requestedFlavor === 'barber') requestedFlavor = 'barberflow';
    // Conta de outro produto com acesso extra ao restaurante: a loja é a do acesso.
    let orgAccount = user;
    if (requestedFlavor === 'grillflow' && req.headers['x-org-slug'] && !APP_ROLES.grillflow.includes(user.role)) {
      const access = await pool.query(
        "SELECT organization_slug FROM user_app_access WHERE user_id = $1 AND app = 'grillflow' LIMIT 1",
        [user.id]
      );
      if (access.rows[0]) orgAccount = { ...user, organization_slug: access.rows[0].organization_slug };
    }
    if (loginOrgMismatch(orgAccount, requestedFlavor, req.headers['x-org-slug'])) {
      console.warn(`[Auth] Login bloqueado: ${user.email} não pertence à organização '${req.headers['x-org-slug']}'`);
      return res.status(403).json({
        error: 'Sua conta não pertence a este restaurante.',
        code: 'ORG_MISMATCH',
      });
    }
    if (requestedFlavor && APP_ROLES[requestedFlavor]) {
      const allowed = APP_ROLES[requestedFlavor];

      // Verifica se o role primário tem acesso
      if (!allowed.includes(user.role)) {
        // Role primário não tem acesso — verifica acessos extras em user_app_access
        const extraRes = await pool.query(
          'SELECT role FROM user_app_access WHERE user_id = $1 AND app = $2 LIMIT 1',
          [user.id, requestedFlavor]
        );

        if (extraRes.rows.length === 0) {
          console.warn(`[Auth] Login bloqueado: role '${user.role}' não permitida no app '${requestedFlavor}' (sem acesso extra)`);
          return res.status(403).json({
            error: `Sua conta não tem acesso a este app.`,
            code: 'ROLE_NOT_ALLOWED',
          });
        }

        // Tem acesso extra — usa o role do acesso extra para gerar o token
        const extraRole = extraRes.rows[0].role;
        console.log(`[Auth] ✅ Login via acesso extra: ${user.email} (${user.role}) → app '${requestedFlavor}' com role '${extraRole}'`);

        const { accessToken, refreshToken } = await openSession(user, { ...user, role: extraRole, app: requestedFlavor });

        return res.json({
          token: accessToken,
          refreshToken,
          expiresIn: JWT_EXPIRES_IN,
          user: {
            id: user.id,
            email: user.email,
            role: extraRole,
            app: requestedFlavor,
            needsPasswordChange: user.needs_password_change,
          }
        });
      }
    }

    const { accessToken, refreshToken } = await openSession(user);

    console.log(`[Auth] ✅ Login bem-sucedido: ${user.email} (${user.role})`);

    res.json({
      token: accessToken,
      refreshToken,
      expiresIn: JWT_EXPIRES_IN,
      user: {
        id: user.id,
        email: user.email,
        role: user.role,
        app: user.app,
        needsPasswordChange: user.needs_password_change,
      }
    });
  } catch (err) {
    console.error('[Auth] Erro no login:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

/**
 * Login desativado de funcionário removido conta como livre para o admin da própria loja:
 * `adminAuth:createEmployeeAccount` reativa essa conta. Para os demais, segue "em uso".
 */
async function isReusableStaffLogin(req, username, account) {
  if (account.active !== false || account.app !== 'grillflow') return false;
  if (!String(account.role || '').startsWith('grill_') || !req.headers.authorization) return false;
  try {
    const { getGrillUserFromRequest } = await import('./routes/convex_emu_core.js');
    const requester = await getGrillUserFromRequest(req);
    const org = String(requester?.orgSlug || '').toLowerCase();
    if (!org || !['grill_admin', 'admin', 'flowos_admin', 'alinhamento_admin'].includes(requester.role)) return false;
    const email = `${username}@${org}.com`;
    if (String(account.email).toLowerCase() !== email
      || String(account.organization_slug || '').toLowerCase() !== org) return false;
    const linked = await grillPool.query(
      'SELECT 1 FROM grill_employees WHERE organization_slug = $1 AND LOWER(login_email) = $2 LIMIT 1',
      [requester.orgSlug, email]
    );
    return linked.rows.length === 0;
  } catch {
    return false;
  }
}

// ── GET /auth/check-username ──────────────────────────────────────────────────
router.get('/check-username', async (req, res) => {
  const username = (req.query.username || '').trim().toLowerCase();
  if (!username) {
    return res.status(400).json({ error: 'Nome de usuário é obrigatório.' });
  }

  try {
    const exists = await pool.query(
      'SELECT id, username, app, email, role, active, organization_slug FROM auth_users WHERE LOWER(username) = $1 LIMIT 1',
      [username]
    );

    if (exists.rows.length === 0 || await isReusableStaffLogin(req, username, exists.rows[0])) {
      return res.json({ available: true });
    }

    const taken = exists.rows[0];
    const suggestions = [];
    let suffix = 1;
    while (suggestions.length < 3 && suffix < 100) {
      const candidate = `${username}${suffix}`;
      const checkCand = await pool.query(
        'SELECT id FROM auth_users WHERE LOWER(username) = $1 LIMIT 1',
        [candidate]
      );
      if (checkCand.rows.length === 0) {
        suggestions.push(candidate);
      }
      suffix++;
    }

    return res.json({
      available: false,
      app: taken.app || null,
      product: productLabel(taken.app),
      suggestions,
    });
  } catch (err) {
    console.error('[Auth] Erro ao verificar username:', err.message);
    res.status(500).json({ error: 'Erro ao verificar disponibilidade.' });
  }
});

// ── POST /auth/register ───────────────────────────────────────────────────────
router.post('/register', requireAuth, async (req, res) => {
  const { email, password, role, organizationSlug, agencyName } = req.body;
  let username = req.body.username;
  const creatorRole = req.user.role;

  if (!email || !password || !role) {
    return res.status(400).json({ error: 'Email, senha e role são obrigatórios.' });
  }

  if (!isValidEmail(email)) {
    return res.status(400).json({ error: 'Informe um e-mail válido.' });
  }

  // Se username não foi passado, gera a partir do email
  if (!username) {
    username = email.split('@')[0];
  }
  username = username.toLowerCase().trim();

  // Verifica se o criador tem permissão para criar a role solicitada
  const allowedRoles = CAN_CREATE[creatorRole] || [];
  if (!allowedRoles.includes(role)) {
    return res.status(403).json({
      error: `Você não tem permissão para criar usuários com a role "${role}".`
    });
  }

  const targetApp = ROLE_APP[role];
  if (!targetApp) {
    return res.status(400).json({ error: `Role desconhecida: "${role}".` });
  }

  try {
    // Dono de restaurante só cria login na própria loja, qualquer que seja o slug enviado.
    let ownerOrgSlug = null;
    if (creatorRole === 'grill_admin') {
      const { getGrillUserFromRequest } = await import('./routes/convex_emu_core.js');
      ownerOrgSlug = (await getGrillUserFromRequest(req))?.orgSlug || null;
      const wanted = String(organizationSlug || '').trim().toLowerCase();
      if (!ownerOrgSlug || (wanted && wanted !== ownerOrgSlug.toLowerCase())) {
        return res.status(403).json({ error: 'Você só pode criar usuários no seu restaurante.' });
      }
    }

    // Checa se email ou username já existem
    const exists = await pool.query(
      'SELECT id, email, username FROM auth_users WHERE email = $1 OR username = $2 LIMIT 1',
      [email.toLowerCase().trim(), username]
    );
    if (exists.rows.length > 0) {
      const match = exists.rows[0];
      if (match.email === email.toLowerCase().trim()) {
        return res.status(409).json({ error: 'Este email já está em uso.' });
      }
      return res.status(409).json({ error: 'Este nome de usuário (username) já está em uso.' });
    }

    // AutoFlow: sem revenda o usuário entra no app e não consegue fazer nada.
    const agency = isAutoflowRole(role)
      ? await resolveAutoflowAgency({ autoPool, creator: req.user, organizationSlug, agencyName })
      : null;

    const passwordHash = await bcrypt.hash(password, BCRYPT_ROUNDS);

    const inserted = await pool.query(
      `INSERT INTO auth_users (username, email, password_hash, role, app, organization_slug, created_by, needs_password_change, active)
       VALUES ($1, $2, $3, $4, $5, $6, $7, true, true)
       RETURNING id, username, email, role, app, needs_password_change`,
      [
        username,
        email.toLowerCase().trim(),
        passwordHash,
        role,
        targetApp,
        ownerOrgSlug || agency?.slug || organizationSlug || null,
        req.user.email,
      ]
    );

    const newUser = inserted.rows[0];
    if (agency) {
      try {
        await linkAutoflowUser({ pool, autoPool, authUser: newUser, role, agency });
      } catch (linkError) {
        // Bancos diferentes, sem transação única: desfaz o login criado acima.
        await pool.query('DELETE FROM auth_users WHERE id = $1', [newUser.id]);
        throw linkError;
      }
    }
    console.log(`[Auth] ✅ Usuário criado: ${newUser.username} / ${newUser.email} (${newUser.role}) por ${req.user.email}`);

    res.status(201).json({
      message: 'Usuário criado com sucesso.',
      user: newUser,
    });
  } catch (err) {
    if (err.status) return res.status(err.status).json({ error: err.message });
    console.error('[Auth] Erro no registro:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── POST /auth/refresh ────────────────────────────────────────────────────────
router.post('/refresh', async (req, res) => {
  const { refreshToken } = req.body;

  if (!refreshToken) {
    return res.status(400).json({ error: 'Refresh token não fornecido.' });
  }

  try {
    const payload = jwt.verify(refreshToken, JWT_REFRESH_SECRET);

    const result = await pool.query(
      'SELECT * FROM auth_users WHERE id = $1 AND active = true LIMIT 1',
      [payload.sub]
    );
    const user = result.rows[0];
    if (!user) {
      return res.status(401).json({ error: 'Refresh token inválido.' });
    }

    // Mesma regra do login: sem o papel principal no app, vale o do acesso extra (relido a cada renovação).
    // Tokens antigos não trazem `app`; o painel web manda o header.
    let app = payload.app || req.headers['x-app-flavor'];
    if (app === 'barber') app = 'barberflow';
    let claims = user;
    if (APP_ROLES[app] && !APP_ROLES[app].includes(user.role)) {
      const extraRes = await pool.query(
        'SELECT role FROM user_app_access WHERE user_id = $1 AND app = $2 LIMIT 1',
        [user.id, app]
      );
      if (extraRes.rows.length > 0) claims = { ...user, role: extraRes.rows[0].role, app };
    }

    let sid = await sessions.find(user, refreshToken);
    const newRefreshToken = signRefreshToken(user.id, app);

    if (sid) {
      // Rotaciona o refresh token desta sessão
      if (!(await sessions.rotate(sid, refreshToken, newRefreshToken))) {
        return res.status(401).json({ error: 'Refresh token inválido.' });
      }
    } else {
      // Token emitido antes das sessões: vale uma vez e vira sessão.
      const claimed = await pool.query(
        'UPDATE auth_users SET refresh_token = NULL WHERE id = $1 AND refresh_token = $2',
        [user.id, refreshToken]
      );
      if (!claimed.rowCount) {
        return res.status(401).json({ error: 'Refresh token inválido.' });
      }
      sid = sessions.newId();
      await sessions.create(sid, user, newRefreshToken);
    }
    const newAccessToken = signAccessToken(claims, sid);

    res.json({
      token: newAccessToken,
      refreshToken: newRefreshToken,
      expiresIn: JWT_EXPIRES_IN,
    });
  } catch (err) {
    console.error('[Auth] Erro no refresh:', err.message);
    res.status(401).json({ error: 'Refresh token inválido ou expirado.' });
  }
});

// ── GET /auth/me ──────────────────────────────────────────────────────────────
router.get('/me', requireAuth, async (req, res) => {
  try {
    const result = await pool.query(
      'SELECT id, email, role, app, organization_slug, needs_password_change, created_at, photo_url FROM auth_users WHERE id = $1 AND active = true',
      [req.user.sub]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'Usuário não encontrado.' });
    }

    res.json({ user: result.rows[0] });
  } catch (err) {
    console.error('[Auth] Erro ao buscar usuário:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── POST /auth/change-password ────────────────────────────────────────────────
router.post('/change-password', requireAuth, async (req, res) => {
  const { currentPassword, newPassword } = req.body;

  if (!currentPassword || !newPassword) {
    return res.status(400).json({ error: 'Senha atual e nova senha são obrigatórias.' });
  }

  if (newPassword.length < 6) {
    return res.status(400).json({ error: 'A nova senha deve ter no mínimo 6 caracteres.' });
  }

  try {
    const result = await pool.query(
      'SELECT * FROM auth_users WHERE id = $1 AND active = true LIMIT 1',
      [req.user.sub]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'Usuário não encontrado.' });
    }

    const user = result.rows[0];
    const passwordOk = await bcrypt.compare(currentPassword, user.password_hash);

    if (!passwordOk) {
      return res.status(401).json({ error: 'Senha atual incorreta.' });
    }
    if (await bcrypt.compare(newPassword, user.password_hash)) {
      return res.status(400).json({ error: 'A nova senha precisa ser diferente da atual.' });
    }

    const newHash = await bcrypt.hash(newPassword, BCRYPT_ROUNDS);
    await pool.query(
      'UPDATE auth_users SET password_hash = $1, needs_password_change = false WHERE id = $2',
      [newHash, user.id]
    );
    // Os outros aparelhos caem; o antigo token único também deixa de valer.
    await pool.query('UPDATE auth_users SET refresh_token = NULL WHERE id = $1 AND $2::boolean', [user.id, Boolean(req.user.sid)]);
    if (req.user.sid) await sessions.keep(req.user.sid, newHash);

    console.log(`[Auth] ✅ Senha alterada para: ${user.email}`);
    res.json({ message: 'Senha alterada com sucesso.' });
  } catch (err) {
    console.error('[Auth] Erro ao alterar senha:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── POST /auth/logout ─────────────────────────────────────────────────────────
router.post('/logout', requireAuth, async (req, res) => {
  try {
    // Sai só deste aparelho; tokens anteriores às sessões usam o campo antigo.
    if (req.user.sid) {
      await sessions.remove(req.user.sid);
    } else {
      await pool.query('UPDATE auth_users SET refresh_token = NULL WHERE id = $1', [req.user.sub]);
    }
    res.json({ message: 'Logout realizado com sucesso.' });
  } catch (err) {
    console.error('[Auth] Erro no logout:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

const FITFLOW_CT_ADMIN_ROLES = ['fitflow_admin', 'fitflow_manager'];

// ── GET /auth/users — Lista usuários (flowos_admin only) ──────────────────────
router.get('/users', requireAuth, async (req, res) => {
  if (req.user.role !== 'flowos_admin' && req.user.role !== 'alinhamento_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS ou Alinhamento.' });
  }

  try {
    const { app } = req.query;
    let query;
    const params = [];

    if (app === 'fitflow') {
      const fitflowRoles = ['fitflow_admin', 'fitflow_manager', 'fitflow_instructor', 'fitflow_user'];
      query = `
        SELECT DISTINCT u.id, u.username, u.email, u.role, u.app, u.organization_slug,
               u.active, u.created_by, u.created_at, u.last_login_at, u.photo_url
        FROM auth_users u
        WHERE (
          (u.app = 'fitflow' AND (u.role = ANY($1::text[]) OR u.role LIKE 'fitflow%'))
          OR EXISTS (
            SELECT 1 FROM user_app_access ea
            WHERE ea.user_id = u.id
              AND (ea.app = 'fitflow' OR ea.role LIKE 'fitflow%')
          )
          OR u.email LIKE '%@member.fitflow'
        )
        ORDER BY u.created_at DESC
      `;
      params.push(fitflowRoles);
    } else if (app) {
      // Retorna usuários cujo app primário OU um app extra corresponde ao filtro
      query = `
        SELECT DISTINCT u.id, u.username, u.email, u.role, u.app, u.organization_slug,
               u.active, u.created_by, u.created_at, u.last_login_at, u.photo_url
        FROM auth_users u
        LEFT JOIN user_app_access ea ON ea.user_id = u.id
        WHERE u.app = $1 OR ea.app = $1
        ORDER BY u.created_at DESC
      `;
      params.push(app);
    } else {
      query = `
        SELECT id, username, email, role, app, organization_slug,
               active, created_by, created_at, last_login_at, photo_url
        FROM auth_users
        ORDER BY created_at DESC
      `;
    }

    const result = await pool.query(query, params);
    const users = result.rows;

    // Busca os acessos extras de todos os usuários retornados de uma vez
    if (users.length > 0) {
      const userIds = users.map(u => u.id);
      const extraRes = await pool.query(
        `SELECT user_id, app, role, organization_slug
         FROM user_app_access
         WHERE user_id = ANY($1::int[])`,
        [userIds]
      );
      // Indexa por user_id
      const extraByUser = {};
      for (const row of extraRes.rows) {
        if (!extraByUser[row.user_id]) extraByUser[row.user_id] = [];
        extraByUser[row.user_id].push({
          app: row.app,
          role: row.role,
          organization_slug: row.organization_slug,
        });
      }
      for (const u of users) {
        u.extra_apps = extraByUser[u.id] || [];
      }

      // Último uso real: `last_login_at` só muda no login com senha; a sessão é renovada enquanto a pessoa usa.
      let seenByUser = new Map();
      try {
        const seenRes = await pool.query(
          `SELECT user_id, MAX(last_used_at) AS last_used_at
           FROM auth_sessions
           WHERE user_id = ANY($1::text[])
           GROUP BY user_id`,
          [userIds.map(String)]
        );
        seenByUser = new Map(seenRes.rows.map((row) => [row.user_id, row.last_used_at]));
      } catch (e) {
        console.error('[Auth] Erro ao buscar último uso das sessões:', e.message);
      }
      for (const u of users) {
        const dates = [u.last_login_at, seenByUser.get(String(u.id))].filter(Boolean);
        u.last_seen_at = dates.length ? new Date(Math.max(...dates.map((d) => new Date(d).getTime()))) : null;
      }
    }

    for (let u of users) {
      if (!u.photo_url) {
        if (u.app === 'tracker' || u.app === 'guardian') {
          const clientRes = await pool.query('SELECT photo_url FROM gt_clients WHERE email = $1 LIMIT 1', [u.email]);
          if (clientRes.rows.length > 0 && clientRes.rows[0].photo_url) {
            u.photo_url = clientRes.rows[0].photo_url;
          }
        } else if (u.app === 'barberflow') {
          try {
            const memberRes = await barberPool.query('SELECT photo_url FROM members WHERE email = $1 LIMIT 1', [u.email]);
            if (memberRes.rows.length > 0 && memberRes.rows[0].photo_url) {
              u.photo_url = memberRes.rows[0].photo_url;
            }
          } catch (e) {
            console.error('[Auth] Erro ao buscar foto do member no barberflow:', e.message);
          }
        } else if (u.app === 'fitflow') {
          try {
            const fitUserRes = await fitflowPool.query('SELECT photo_url FROM users WHERE email = $1 LIMIT 1', [u.email]);
            if (fitUserRes.rows.length > 0 && fitUserRes.rows[0].photo_url) {
              u.photo_url = fitUserRes.rows[0].photo_url;
            } else {
              const memberRes = await fitflowPool.query('SELECT photo_url FROM members WHERE LOWER(email) = $1 LIMIT 1', [u.email.toLowerCase()]);
              if (memberRes.rows.length > 0 && memberRes.rows[0].photo_url) {
                u.photo_url = memberRes.rows[0].photo_url;
              }
            }
          } catch (e) {
            console.error('[Auth] Erro ao buscar foto do usuário no fitflow:', e.message);
          }
        }
      }
    }

    res.json({ users });
  } catch (err) {
    console.error('[Auth] Erro ao listar usuários:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});


/** Corretor ImobGrowth que sai não pode ficar segurando atendimento (mesma regra de team.js). */
async function releaseImobWork(userId) {
  await pool.query(
    "UPDATE ig_leads SET assigned_to = NULL WHERE assigned_to = $1 AND status NOT IN ('fechado', 'perdido')",
    [String(userId)]
  );
  await pool.query('UPDATE ig_tasks SET assigned_to = NULL WHERE assigned_to = $1 AND done_at IS NULL', [String(userId)]);
}

// ── PUT /auth/users/:id — Atualiza um usuário (flowos_admin only) ─────────────
router.put('/users/:id', requireAuth, async (req, res) => {
  if (req.user.role !== 'flowos_admin' && req.user.role !== 'alinhamento_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }

  const { id } = req.params;
  const { email, username, role, organizationSlug, active, password } = req.body;

  if (!email || !role) {
    return res.status(400).json({ error: 'Email e role são obrigatórios.' });
  }

  if (!isValidEmail(email)) {
    return res.status(400).json({ error: 'Informe um e-mail válido.' });
  }

  try {
    // 1. Busca os dados atuais do usuário para verificar o app e email antigo
    const userRes = await pool.query('SELECT email, app FROM auth_users WHERE id = $1', [id]);
    if (userRes.rows.length === 0) {
      return res.status(404).json({ error: 'Usuário não encontrado.' });
    }
    const oldUser = userRes.rows[0];
    const oldEmail = oldUser.email;
    const appFlavor = oldUser.app;

    // 2. Atualiza no banco principal auth_users
    let query = 'UPDATE auth_users SET email = $1, username = $2, role = $3, organization_slug = $4, active = $5';
    const params = [
      email.toLowerCase().trim(),
      username ? username.toLowerCase().trim() : email.split('@')[0].toLowerCase(),
      role,
      organizationSlug || null,
      active !== false
    ];

    if (password && password.trim().length > 0) {
      const passwordHash = await bcrypt.hash(password, 12);
      query += ', password_hash = $6, needs_password_change = true';
      params.push(passwordHash);
    }

    query += ' WHERE id = $' + (params.length + 1)
      + ' RETURNING id, username, email, role, app, organization_slug, active';
    params.push(id);

    const updateRes = await pool.query(query, params);
    const updatedUser = updateRes.rows[0];

    // 3. Atualização em cascata nas tabelas específicas de cada flavor
    const newEmail = email.toLowerCase().trim();
    if (appFlavor === 'barberflow') {
      const name = username || newEmail.split('@')[0];
      await barberPool.query(
        'UPDATE members SET email = $1, name = $2, role = $3 WHERE email = $4',
        [newEmail, name, role === 'barber' ? 'barbeiro' : 'admin', oldEmail]
      );
      await barberPool.query(
        'UPDATE users SET email = $1, name = $2, role = $3 WHERE email = $4',
        [newEmail, name, role === 'barber' ? 'Employee' : 'Manager', oldEmail]
      );
    } else if (appFlavor === 'grillflow') {
      await grillPool.query(
        'UPDATE grill_users SET email = $1, role = $2 WHERE email = $3',
        [newEmail, role === 'grill_admin' ? 'admin' : 'employee', oldEmail]
      );
    } else if (appFlavor === 'tracker' || appFlavor === 'guardian') {
      try {
        // Verifica se já existe um cliente com o novo email em gt_clients
        const clientExists = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [newEmail]);
        if (clientExists.rows.length === 0) {
          await pool.query(
            'UPDATE gt_clients SET email = $1 WHERE email = $2',
            [newEmail, oldEmail]
          );
        } else {
          console.warn(`[Auth] gt_clients com email ${newEmail} já existe. Não foi feita a atualização em cascata de email.`);
        }
      } catch (err) {
        console.error('[Auth] Erro ao atualizar em cascata email em gt_clients:', err.message);
      }
    }

    if (appFlavor === 'imobgrowth' && role === 'imobgrowth_corretor' && active === false) {
      await releaseImobWork(id);
    }

    console.log(`[Auth] ✅ Usuário ID ${id} atualizado por ${req.user.email}`);
    res.json({ message: 'Usuário atualizado com sucesso.', user: updatedUser });
  } catch (err) {
    if (err.code === '23505') {
      const field = String(err.constraint || '').includes('username') ? 'nome de usuário' : 'e-mail';
      return res.status(409).json({ error: `Este ${field} já está em uso.` });
    }
    console.error('[Auth] Erro ao atualizar usuário:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── POST /auth/users/:id/extra-app — Adiciona acesso extra a um app ─────────────
router.post('/users/:id/extra-app', requireAuth, async (req, res) => {
  if (req.user.role !== 'flowos_admin' && req.user.role !== 'alinhamento_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }

  const { id } = req.params;
  const { app, role, organization_slug } = req.body;

  if (!app || !role) {
    return res.status(400).json({ error: 'app e role são obrigatórios.' });
  }

  // Valida se a role pertence ao app informado
  const expectedApp = ROLE_APP[role];
  if (!expectedApp) {
    return res.status(400).json({ error: `Role desconhecida: "${role}".` });
  }
  if (expectedApp !== app) {
    return res.status(400).json({ error: `A role "${role}" não pertence ao app "${app}".` });
  }

  try {
    // Garante que o usuário existe
    const userRes = await pool.query('SELECT id, app FROM auth_users WHERE id = $1', [id]);
    if (userRes.rows.length === 0) {
      return res.status(404).json({ error: 'Usuário não encontrado.' });
    }
    if (userRes.rows[0].app === app) {
      return res.status(409).json({ error: `O app "${app}" já é o app principal deste usuário.` });
    }

    // Upsert — se já existir para este app, atualiza a role
    await pool.query(
      `INSERT INTO user_app_access (user_id, app, role, organization_slug)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (user_id, app) DO UPDATE SET role = EXCLUDED.role, organization_slug = EXCLUDED.organization_slug`,
      [id, app, role, organization_slug || null]
    );

    console.log(`[Auth] ✅ Acesso extra adicionado: user ${id} → app "${app}" (${role}) por ${req.user.email}`);
    res.json({ message: `Acesso ao app "${app}" adicionado com sucesso.` });
  } catch (err) {
    console.error('[Auth] Erro ao adicionar acesso extra:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── DELETE /auth/users/:id/extra-app/:appName — Remove acesso extra ─────────────
router.delete('/users/:id/extra-app/:appName', requireAuth, async (req, res) => {
  if (req.user.role !== 'flowos_admin' && req.user.role !== 'alinhamento_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }

  const { id, appName } = req.params;

  try {
    const result = await pool.query(
      'DELETE FROM user_app_access WHERE user_id = $1 AND app = $2 RETURNING id',
      [id, appName]
    );

    if (result.rowCount === 0) {
      return res.status(404).json({ error: 'Acesso extra não encontrado para este usuário/app.' });
    }

    console.log(`[Auth] ❌ Acesso extra removido: user ${id} → app "${appName}" por ${req.user.email}`);
    res.json({ message: `Acesso ao app "${appName}" removido com sucesso.` });
  } catch (err) {
    console.error('[Auth] Erro ao remover acesso extra:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── GET /auth/fga-permissions — Retorna todas as permissões FGA (apenas admin) ────
router.get('/fga-permissions', requireAuth, async (req, res) => {
  if (req.user.role !== 'flowos_admin' && req.user.role !== 'alinhamento_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }

  try {
    const result = await pool.query('SELECT email, allowed_product_ids AS "allowedProductIds", has_vps_monitor AS "hasVpsMonitor", has_marketing AS "hasMarketing", has_planning AS "hasPlanning", has_full_admin AS "hasFullAdmin" FROM fga_user_permissions');
    res.json(result.rows);
  } catch (err) {
    console.error('[Auth] Erro ao buscar permissões FGA:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── GET /auth/fga-permissions/my-permissions — Retorna permissões do próprio usuário logado ────
router.get('/fga-permissions/my-permissions', requireAuth, async (req, res) => {
  try {
    const email = req.user.email;
    const result = await pool.query(
      'SELECT allowed_product_ids AS "allowedProductIds", has_vps_monitor AS "hasVpsMonitor", has_marketing AS "hasMarketing", has_planning AS "hasPlanning", has_full_admin AS "hasFullAdmin" FROM fga_user_permissions WHERE email = $1',
      [email]
    );
    if (result.rows.length === 0) {
      return res.json({
        allowedProductIds: [],
        hasVpsMonitor: false,
        hasMarketing: false,
        hasPlanning: true,
        hasFullAdmin: false,
      });
    }
    res.json(result.rows[0]);
  } catch (err) {
    console.error('[Auth] Erro ao buscar minhas permissões FGA:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── POST /auth/fga-permissions — Salva ou atualiza permissões de um e-mail (apenas admin) ────
router.post('/fga-permissions', requireAuth, async (req, res) => {
  if (req.user.role !== 'flowos_admin' && req.user.role !== 'alinhamento_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }

  const { email, allowedProductIds, hasVpsMonitor, hasMarketing, hasPlanning, hasFullAdmin } = req.body;
  if (!email) {
    return res.status(400).json({ error: 'E-mail é obrigatório.' });
  }

  const cleanEmail = email.toLowerCase().trim();

  try {
    await pool.query(
      `INSERT INTO fga_user_permissions (email, allowed_product_ids, has_vps_monitor, has_marketing, has_planning, has_full_admin, updated_at)
       VALUES ($1, $2, $3, $4, $5, $6, NOW())
       ON CONFLICT (email) DO UPDATE SET
         allowed_product_ids = EXCLUDED.allowed_product_ids,
         has_vps_monitor = EXCLUDED.has_vps_monitor,
         has_marketing = EXCLUDED.has_marketing,
         has_planning = EXCLUDED.has_planning,
         has_full_admin = EXCLUDED.has_full_admin,
         updated_at = NOW()`,
      [cleanEmail, allowedProductIds || [], hasVpsMonitor || false, hasMarketing || false, hasPlanning !== false, hasFullAdmin || false]
    );
    res.json({ message: 'Permissões FGA atualizadas com sucesso.' });
  } catch (err) {
    console.error('[Auth] Erro ao salvar permissões FGA:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── DELETE /auth/users/:id — Exclui um usuário (flowos_admin only) ─────────────
router.delete('/users/:id', requireAuth, async (req, res) => {
  if (req.user.role !== 'flowos_admin' && req.user.role !== 'alinhamento_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }

  const { id } = req.params;

  if (String(req.user.sub) === String(id)) {
    return res.status(400).json({ error: 'Você não pode excluir a própria conta.' });
  }

  try {
    // 1. Busca os dados atuais do usuário para obter o email e app
    const userRes = await pool.query('SELECT email, app FROM auth_users WHERE id = $1', [id]);
    if (userRes.rows.length === 0) {
      return res.status(404).json({ error: 'Usuário não encontrado.' });
    }
    const user = userRes.rows[0];
    const email = user.email;
    const appFlavor = user.app;

    // Antes de apagar o login: ig_members e os responsáveis não têm chave estrangeira para auth_users.
    if (appFlavor === 'imobgrowth') {
      await releaseImobWork(id);
      await pool.query('DELETE FROM ig_members WHERE user_id = $1', [String(id)]);
    }

    // 2. Exclui da tabela auth_users (user_app_access é excluído em cascata)
    await pool.query('DELETE FROM auth_users WHERE id = $1', [id]);

    // 3. Exclusão em cascata nas tabelas específicas de cada flavor
    if (appFlavor === 'barberflow') {
      await barberPool.query('DELETE FROM members WHERE email = $1', [email]);
      await barberPool.query('DELETE FROM users WHERE email = $1', [email]);
    } else if (appFlavor === 'grillflow') {
      await grillPool.query('DELETE FROM grill_users WHERE email = $1', [email]);
    } else if (appFlavor === 'autoflow') {
      await autoPool.query('DELETE FROM auto_users WHERE email = $1', [email]);
    }

    console.log(`[Auth] ❌ Usuário ID ${id} (${email}) excluído por ${req.user.email}`);
    res.json({ message: 'Usuário excluído com sucesso.' });
  } catch (err) {
    console.error('[Auth] Erro ao excluir usuário:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── POST /auth/upload — Upload de arquivos de branding ───────────────────────
router.post('/upload', requireAuth, upload.single('file'), (req, res) => {
  if (!req.file) {
    return res.status(400).json({ error: 'Nenhum arquivo enviado.' });
  }

  try {
    const rawHost = (req.get('host') || '').split(':')[0];
    const isLocal = rawHost === 'localhost' || rawHost === '127.0.0.1';
    const forwardedProto = req.headers['x-forwarded-proto'];
    let protocol = req.secure || forwardedProto === 'https' ? 'https' : 'http';
    let host = req.get('host') || 'localhost:4000';

    // Produção: nunca devolver http://IP (Mixed Content no Flutter Web/Vercel)
    if (!isLocal) {
      protocol = 'https';
      if (
        rawHost === '167.172.136.42' ||
        rawHost === 'api.fgaos.com.br' ||
        !rawHost
      ) {
        host = 'api.fgaos.com.br';
      }
    }

    const fileUrl = `${protocol}://${host}/uploads/${req.file.filename}`;

    console.log(`[Upload] ✅ Arquivo salvo: ${req.file.filename} -> ${fileUrl}`);
    res.json({ url: fileUrl });
  } catch (err) {
    console.error('[Upload] Erro ao processar arquivo:', err.message);
    res.status(500).json({ error: 'Erro ao gerar URL pública do arquivo.' });
  }
});

// ── POST /auth/check-email ────────────────────────────────────────────────────
// Verifica se um e-mail está cadastrado em um app específico.
// Retorna { exists: true/false } — usado para feedback em tempo real no frontend.
router.post('/check-email', async (req, res) => {
  const email = (req.body.email || '').trim().toLowerCase();
  const app   = (req.body.app   || '').trim().toLowerCase();

  if (!email || !app) {
    return res.status(400).json({ error: 'E-mail e app são obrigatórios.' });
  }

  if (!isValidEmail(email)) {
    return res.status(400).json({ error: 'Informe um e-mail válido.' });
  }

  try {
    const result = await pool.query(
      'SELECT id FROM auth_users WHERE email = $1 AND app = $2 AND active = true LIMIT 1',
      [email, app]
    );
    return res.json({ exists: result.rows.length > 0 });
  } catch (err) {
    console.error('[Auth] Erro no check-email:', err.message);
    return res.status(500).json({ error: 'Erro interno.' });
  }
});

// ── POST /auth/forgot-password ────────────────────────────────────────────────
router.post('/forgot-password', async (req, res) => {
  const email = (req.body.email || '').trim().toLowerCase();

  if (!email) {
    return res.status(400).json({ error: 'O e-mail é obrigatório.' });
  }

  if (!isValidEmail(email)) {
    return res.status(400).json({ error: 'Informe um e-mail válido.' });
  }

  try {
    // 1. Verifica se o usuário existe
    const result = await pool.query(
      'SELECT id, email, username FROM auth_users WHERE email = $1 AND active = true LIMIT 1',
      [email]
    );

    if (result.rows.length === 0) {
      // Por segurança, retorna mensagem genérica para evitar enumeração de e-mails
      return res.json({ message: 'Se o e-mail estiver cadastrado, você receberá um código de recuperação.' });
    }

    const user = result.rows[0];

    // 2. Gera o código de 6 dígitos e expiração (15 minutos)
    const resetCode = Math.floor(100000 + Math.random() * 900000).toString();
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000); // 15 minutos

    // 3. Salva no banco de dados
    await pool.query(
      'UPDATE auth_users SET reset_code = $1, reset_code_expires = $2 WHERE id = $3',
      [resetCode, expiresAt, user.id]
    );

    // 4. Envia o e-mail utilizando o helper configurado com Resend
    // Pedido vindo do ImobGrowth sai com o remetente e o nome dele, quando IMOB_EMAIL_FROM existe.
    const imobFrom = req.headers['x-app-flavor'] === 'imobgrowth' ? process.env.IMOB_EMAIL_FROM : undefined;
    const brand = imobFrom ? 'ImobGrowth' : 'FlowOS';
    await sendEmail({
      to: user.email,
      ...(imobFrom ? { from: imobFrom } : {}),
      subject: `Recuperação de Senha — ${brand}`,
      html: `
        <div style="font-family: sans-serif; max-width: 500px; margin: 0 auto; padding: 20px; border: 1px solid #eee; border-radius: 8px;">
          <h2 style="color: #00E5FF; text-align: center; margin-bottom: 24px;">Recuperação de Senha</h2>
          <p>Olá,</p>
          <p>Recebemos uma solicitação de redefinição de senha para o seu usuário <strong>${user.username}</strong> no ${brand}.</p>
          <p>Utilize o código de verificação abaixo para prosseguir com a redefinição diretamente no aplicativo:</p>
          <div style="text-align: center; margin: 32px 0;">
            <span style="font-size: 32px; font-weight: bold; letter-spacing: 6px; color: #00E5FF; background: #0b0c10; padding: 12px 24px; border-radius: 8px; border: 1px solid #00E5FF;">
              ${resetCode}
            </span>
          </div>
          <p style="color: #666; font-size: 13px;">Atenção: Este código é de uso único e expira em 15 minutos.</p>
          <p>Se você não solicitou a redefinição de senha, por favor ignore este e-mail.</p>
          <br />
          <hr style="border: none; border-top: 1px solid #eee;" />
          <p style="font-size: 11px; color: #999; text-align: center;">${brand} Security Team</p>
        </div>
      `,
    });

    console.log(`[Auth] 📬 Código de recuperação enviado para: ${user.email}`);
    res.json({ message: 'Se o e-mail estiver cadastrado, você receberá um código de recuperação.' });
  } catch (err) {
    console.error('[Auth] Erro no forgot-password:', err.message);
    res.status(500).json({ error: 'Erro interno ao processar solicitação.' });
  }
});

// ── POST /auth/reset-password ─────────────────────────────────────────────────
router.post('/reset-password', async (req, res) => {
  const email = (req.body.email || '').trim().toLowerCase();
  const code = (req.body.code || '').trim();
  const newPassword = (req.body.newPassword || '').trim();

  if (!email || !code || !newPassword) {
    return res.status(400).json({ error: 'E-mail, código e nova senha são obrigatórios.' });
  }

  if (!isValidEmail(email)) {
    return res.status(400).json({ error: 'Informe um e-mail válido.' });
  }

  if (newPassword.length < 6) {
    return res.status(400).json({ error: 'A nova senha deve ter no mínimo 6 caracteres.' });
  }

  try {
    // 1. Busca o usuário
    const result = await pool.query(
      'SELECT id, reset_code, reset_code_expires FROM auth_users WHERE email = $1 AND active = true LIMIT 1',
      [email]
    );

    if (result.rows.length === 0) {
      return res.status(400).json({ error: 'Código de verificação ou e-mail inválidos.' });
    }

    const user = result.rows[0];

    // 2. Valida o código e expiração
    if (!user.reset_code || user.reset_code !== code) {
      return res.status(400).json({ error: 'Código de verificação inválido.' });
    }

    const expiryTime = new Date(user.reset_code_expires);
    if (expiryTime.getTime() < Date.now()) {
      return res.status(400).json({ error: 'Código de verificação expirado. Solicite um novo código.' });
    }

    // 3. Hasheia a nova senha e atualiza no banco de dados
    const passwordHash = await bcrypt.hash(newPassword, BCRYPT_ROUNDS);
    await pool.query(
      'UPDATE auth_users SET password_hash = $1, reset_code = NULL, reset_code_expires = NULL, needs_password_change = false WHERE id = $2',
      [passwordHash, user.id]
    );

    console.log(`[Auth] ✅ Senha redefinida com sucesso para o usuário ID: ${user.id}`);
    res.json({ message: 'Senha redefinida com sucesso. Faça login com a nova senha.' });
  } catch (err) {
    console.error('[Auth] Erro no reset-password:', err.message);
    res.status(500).json({ error: 'Erro interno ao redefinir a senha.' });
  }
});

export default router;
