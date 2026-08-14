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
import { grillPool } from './db_grill.js';
import { barberPool } from './db_barber.js';
import multer from 'multer';
import path from 'path';
import fs from 'fs';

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

const JWT_SECRET         = process.env.JWT_SECRET         || 'CHANGE_ME_IN_PRODUCTION';
const JWT_REFRESH_SECRET = process.env.JWT_REFRESH_SECRET || 'CHANGE_ME_REFRESH_IN_PRODUCTION';
const JWT_EXPIRES_IN     = process.env.JWT_EXPIRES_IN     || '24h';
const REFRESH_EXPIRES_IN = '30d';
const BCRYPT_ROUNDS      = 12;

// ── Hierarquia de permissões ──────────────────────────────────────────────────
//
// flowos_admin → pode criar usuários em TODOS os apps
//
// barber_admin → pode criar:  barber, barber_receptionist
// grill_admin  → pode criar:  grill_garcom, grill_cozinheiro, grill_caixa
// tracker_admin → pode criar: tracker_user
//
const CAN_CREATE = {
  flowos_admin:    ['barber_admin', 'barber', 'barber_receptionist',
                    'grill_admin', 'grill_garcom', 'grill_cozinheiro', 'grill_caixa',
                    'tracker_admin', 'tracker_user',
                    'flowos_admin'],
  barber_admin:    ['barber', 'barber_receptionist'],
  grill_admin:     ['grill_garcom', 'grill_cozinheiro', 'grill_caixa'],
  tracker_admin:   ['tracker_user'],
};

// ── Quais roles podem acessar cada app (flavor) ───────────────────────────────
//
// flowos_admin pode acessar QUALQUER app.
// Cada flavor só aceita seus próprios roles.
//
const APP_ROLES = {
  flowos:     ['flowos_admin'],
  barberflow: ['flowos_admin', 'barber_admin', 'barber', 'barber_receptionist'],
  grillflow:  ['flowos_admin', 'grill_admin', 'grill_garcom', 'grill_cozinheiro', 'grill_caixa'],
  tracker:    ['flowos_admin', 'tracker_admin', 'tracker_user'],
};

export { APP_ROLES };

// Role → qual pool/banco de dados usar para salvar o usuário
const ROLE_APP = {
  flowos_admin:       'flowos',
  barber_admin:       'barberflow',
  barber:             'barberflow',
  barber_receptionist:'barberflow',
  grill_admin:        'grillflow',
  grill_garcom:       'grillflow',
  grill_cozinheiro:   'grillflow',
  grill_caixa:        'grillflow',
  tracker_admin:      'tracker',
  tracker_user:       'tracker',
};

// ── Helpers ───────────────────────────────────────────────────────────────────

function signAccessToken(user) {
  return jwt.sign(
    {
      sub:   user.id,
      email: user.email,
      role:  user.role,
      app:   user.app,
    },
    JWT_SECRET,
    { expiresIn: JWT_EXPIRES_IN }
  );
}

function signRefreshToken(userId) {
  return jwt.sign(
    { sub: userId },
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
    const allowed  = APP_ROLES[flavor] ?? [];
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
router.post('/login', async (req, res) => {
  // Aceita tanto 'login' (email ou username) quanto 'email' por compatibilidade
  const login    = (req.body.login || req.body.email || '').trim().toLowerCase();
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
    if (requestedFlavor && APP_ROLES[requestedFlavor]) {
      const allowed = APP_ROLES[requestedFlavor];
      if (!allowed.includes(user.role)) {
        console.warn(`[Auth] Login bloqueado: role '${user.role}' não permitida no app '${requestedFlavor}'`);
        return res.status(403).json({
          error: `Sua conta (${user.role}) não tem acesso a este app.`,
          code: 'ROLE_NOT_ALLOWED',
        });
      }
    }

    const accessToken  = signAccessToken(user);
    const refreshToken = signRefreshToken(user.id);

    // Salva o refresh token no banco
    await pool.query(
      'UPDATE auth_users SET refresh_token = $1, last_login_at = NOW() WHERE id = $2',
      [refreshToken, user.id]
    );

    console.log(`[Auth] ✅ Login bem-sucedido: ${user.email} (${user.role})`);

    res.json({
      token: accessToken,
      refreshToken,
      expiresIn: JWT_EXPIRES_IN,
      user: {
        id:    user.id,
        email: user.email,
        role:  user.role,
        app:   user.app,
        needsPasswordChange: user.needs_password_change,
      }
    });
  } catch (err) {
    console.error('[Auth] Erro no login:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── GET /auth/check-username ──────────────────────────────────────────────────
router.get('/check-username', async (req, res) => {
  const username = (req.query.username || '').trim().toLowerCase();
  if (!username) {
    return res.status(400).json({ error: 'Nome de usuário é obrigatório.' });
  }

  try {
    const exists = await pool.query(
      'SELECT id FROM auth_users WHERE username = $1 LIMIT 1',
      [username]
    );

    if (exists.rows.length === 0) {
      return res.json({ available: true });
    }

    // Sugere nomes disponíveis
    const suggestions = [];
    let suffix = 1;
    while (suggestions.length < 3 && suffix < 100) {
      const candidate = `${username}${suffix}`;
      const checkCand = await pool.query(
        'SELECT id FROM auth_users WHERE username = $1 LIMIT 1',
        [candidate]
      );
      if (checkCand.rows.length === 0) {
        suggestions.push(candidate);
      }
      suffix++;
    }

    return res.json({ available: false, suggestions });
  } catch (err) {
    console.error('[Auth] Erro ao verificar username:', err.message);
    res.status(500).json({ error: 'Erro ao verificar disponibilidade.' });
  }
});

// ── POST /auth/register ───────────────────────────────────────────────────────
router.post('/register', requireAuth, async (req, res) => {
  const { email, password, role, organizationSlug } = req.body;
  let username = req.body.username;
  const creatorRole = req.user.role;

  if (!email || !password || !role) {
    return res.status(400).json({ error: 'Email, senha e role são obrigatórios.' });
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
        organizationSlug || null,
        req.user.email,
      ]
    );

    const newUser = inserted.rows[0];
    console.log(`[Auth] ✅ Usuário criado: ${newUser.username} / ${newUser.email} (${newUser.role}) por ${req.user.email}`);

    res.status(201).json({
      message: 'Usuário criado com sucesso.',
      user: newUser,
    });
  } catch (err) {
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

    // Verifica se o refresh token bate com o do banco
    const result = await pool.query(
      'SELECT * FROM auth_users WHERE id = $1 AND refresh_token = $2 AND active = true LIMIT 1',
      [payload.sub, refreshToken]
    );

    if (result.rows.length === 0) {
      return res.status(401).json({ error: 'Refresh token inválido.' });
    }

    const user = result.rows[0];
    const newAccessToken  = signAccessToken(user);
    const newRefreshToken = signRefreshToken(user.id);

    // Rotaciona o refresh token
    await pool.query(
      'UPDATE auth_users SET refresh_token = $1 WHERE id = $2',
      [newRefreshToken, user.id]
    );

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
      'SELECT id, email, role, app, organization_slug, needs_password_change, created_at FROM auth_users WHERE id = $1 AND active = true',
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

    const newHash = await bcrypt.hash(newPassword, BCRYPT_ROUNDS);
    await pool.query(
      'UPDATE auth_users SET password_hash = $1, needs_password_change = false WHERE id = $2',
      [newHash, user.id]
    );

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
    // Invalida o refresh token no banco
    await pool.query(
      'UPDATE auth_users SET refresh_token = NULL WHERE id = $1',
      [req.user.sub]
    );
    res.json({ message: 'Logout realizado com sucesso.' });
  } catch (err) {
    console.error('[Auth] Erro no logout:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── GET /auth/users — Lista usuários (flowos_admin only) ──────────────────────
router.get('/users', requireAuth, async (req, res) => {
  if (req.user.role !== 'flowos_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }

  try {
    const { app } = req.query;
    let query = 'SELECT id, username, email, role, app, organization_slug, active, created_by, created_at, last_login_at FROM auth_users';
    const params = [];

    if (app) {
      query += ' WHERE app = $1';
      params.push(app);
    }

    query += ' ORDER BY created_at DESC';
    const result = await pool.query(query, params);
    res.json({ users: result.rows });
  } catch (err) {
    console.error('[Auth] Erro ao listar usuários:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── PUT /auth/users/:id — Atualiza um usuário (flowos_admin only) ─────────────
router.put('/users/:id', requireAuth, async (req, res) => {
  if (req.user.role !== 'flowos_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }

  const { id } = req.params;
  const { email, username, role, organizationSlug, active, password } = req.body;

  if (!email || !role) {
    return res.status(400).json({ error: 'Email e role são obrigatórios.' });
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

    query += ' WHERE id = $' + (params.length + 1) + ' RETURNING *';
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
    }

    console.log(`[Auth] ✅ Usuário ID ${id} atualizado por ${req.user.email}`);
    res.json({ message: 'Usuário atualizado com sucesso.', user: updatedUser });
  } catch (err) {
    console.error('[Auth] Erro ao atualizar usuário:', err.message);
    res.status(500).json({ error: 'Erro interno no servidor.' });
  }
});

// ── DELETE /auth/users/:id — Exclui um usuário (flowos_admin only) ─────────────
router.delete('/users/:id', requireAuth, async (req, res) => {
  if (req.user.role !== 'flowos_admin') {
    return res.status(403).json({ error: 'Acesso restrito ao administrador FlowOS.' });
  }

  const { id } = req.params;

  try {
    // 1. Busca os dados atuais do usuário para obter o email e app
    const userRes = await pool.query('SELECT email, app FROM auth_users WHERE id = $1', [id]);
    if (userRes.rows.length === 0) {
      return res.status(404).json({ error: 'Usuário não encontrado.' });
    }
    const user = userRes.rows[0];
    const email = user.email;
    const appFlavor = user.app;

    // 2. Exclui da tabela auth_users
    await pool.query('DELETE FROM auth_users WHERE id = $1', [id]);

    // 3. Exclusão em cascata nas tabelas específicas de cada flavor
    if (appFlavor === 'barberflow') {
      await barberPool.query('DELETE FROM members WHERE email = $1', [email]);
      await barberPool.query('DELETE FROM users WHERE email = $1', [email]);
    } else if (appFlavor === 'grillflow') {
      await grillPool.query('DELETE FROM grill_users WHERE email = $1', [email]);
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
    const protocol = req.secure || req.headers['x-forwarded-proto'] === 'https' ? 'https' : 'http';
    const host = req.get('host');
    const fileUrl = `${protocol}://${host}/uploads/${req.file.filename}`;
    
    console.log(`[Upload] ✅ Arquivo salvo: ${req.file.filename} -> ${fileUrl}`);
    res.json({ url: fileUrl });
  } catch (err) {
    console.error('[Upload] Erro ao processar arquivo:', err.message);
    res.status(500).json({ error: 'Erro ao gerar URL pública do arquivo.' });
  }
});

export default router;
