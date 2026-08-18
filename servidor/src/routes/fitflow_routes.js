import { fitflowPool } from '../db_fitflow.js';
import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, JWT_SECRET } from './convex_emu_core.js';
import jwt from 'jsonwebtoken';
import bcrypt from 'bcrypt';

// Helper: busca o usuário FitFlow a partir do request
async function getFitflowUser(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email) return null;

  const result = await fitflowPool.query(
    'SELECT * FROM users WHERE email = $1 LIMIT 1',
    [email]
  );
  return result.rows[0] || null;
}

export const fitflowQueries = {
  // auth:me — retorna o contexto do usuário logado
  'auth:me': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return null;

    const userRes = await fitflowPool.query(
      'SELECT id, name, email, role, organization_id as "organizationId", username FROM users WHERE email = $1 LIMIT 1',
      [email]
    );
    const user = userRes.rows[0];
    if (!user) return null;

    // Busca dados do aluno/membro se houver
    const memberRes = await fitflowPool.query(
      'SELECT id, birth_date as "birthDate", plan_id as "planId", category_id as "categoryId" FROM members WHERE email = $1 LIMIT 1',
      [email]
    );
    const member = memberRes.rows[0] || null;

    let ctName = undefined;
    let ctLogoUrl = undefined;
    if (user.organizationId) {
      const ctRes = await fitflowPool.query(
        'SELECT name, logo_url as "logoUrl" FROM organizations WHERE id = $1 LIMIT 1',
        [user.organizationId]
      );
      const ct = ctRes.rows[0];
      if (ct) {
        ctName = ct.name;
        ctLogoUrl = ct.logoUrl;
      }
    }

    return {
      _id: user.id,
      name: user.name,
      email: user.email,
      role: user.role.toLowerCase(), // frontend espera em minúsculas
      ctId: user.organizationId,
      ctName,
      ctLogoUrl,
      memberId: member?.id,
      memberBirthDate: member?.birthDate ? new Date(member.birthDate).getTime() : undefined,
      memberPlanId: member?.planId,
      memberCategoryId: member?.categoryId,
    };
  },

  // cts:getMyCT — retorna os detalhes do CT ativo
  'cts:getMyCT': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return null;

    const ctRes = await fitflowPool.query(
      'SELECT * FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    return toConvex(ctRes.rows[0]);
  },

  // plans:getPlans — lista os planos da academia
  'plans:getPlans': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM fit_plans WHERE organization_id = $1 AND active = true ORDER BY name ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // categories:listByToken — lista as turmas da academia
  'categories:listByToken': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM categories WHERE organization_id = $1 AND active = true ORDER BY name ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // members:listAllActiveStudents — lista os alunos ativos
  'members:listAllActiveStudents': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      `SELECT * FROM members 
       WHERE organization_id = $1 
         AND status = 'active' 
         AND 'student' = ANY(roles) 
       ORDER BY name ASC`,
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // payments:listByStudentId — faturas do aluno
  'payments:listByStudentId': async (req, args) => {
    const { studentId } = args;
    if (!studentId) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM payments WHERE member_id = $1 ORDER BY due_date DESC',
      [studentId]
    );
    return result.rows.map(r => toConvex(r));
  },

  // attendance:listByStudentId — presenças/check-ins do aluno
  'attendance:listByStudentId': async (req, args) => {
    const { studentId } = args;
    if (!studentId) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM checkins WHERE member_id = $1 ORDER BY checked_at DESC',
      [studentId]
    );
    return result.rows.map(r => toConvex(r));
  },

  // tutorials:listAdmin — tutoriais da academia
  'tutorials:listAdmin': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM ct_tutorials WHERE organization_id = $1 AND active = true ORDER BY title ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // discountCoupons:listByCT — cupons da academia
  'discountCoupons:listByCT': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM discount_coupons WHERE organization_id = $1 AND active = true ORDER BY code ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // sponsors:list — patrocinadores
  'sponsors:list': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      "SELECT * FROM sponsors WHERE organization_id = $1 AND status = 'active' ORDER BY name ASC",
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // sponsorPlans:list — planos de patrocínio
  'sponsorPlans:list': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM sponsor_plans WHERE organization_id = $1 AND active = true ORDER BY name ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // store:listAdminProducts — produtos da loja
  'store:listAdminProducts': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM store_products WHERE organization_id = $1 AND active = true ORDER BY name ASC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  },

  // store:listAdminOrders — pedidos da loja
  'store:listAdminOrders': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return [];

    const result = await fitflowPool.query(
      'SELECT * FROM store_orders WHERE organization_id = $1 ORDER BY created_at DESC',
      [user.organization_id]
    );
    return result.rows.map(r => toConvex(r));
  }
};

export const fitflowMutations = {
  // auth:login — autenticação por email + senha
  'auth:login': async (req, args) => {
    const { email, password } = args;
    const normalizedEmail = email.toLowerCase().trim();

    // 1. Busca na tabela global auth_users
    const authRes = await pool.query(
      'SELECT * FROM auth_users WHERE email = $1 LIMIT 1',
      [normalizedEmail]
    );

    if (authRes.rows.length === 0) {
      throw new Error('Email ou senha incorretos.');
    }

    const authUser = authRes.rows[0];
    const passwordOk = await bcrypt.compare(password, authUser.password_hash);
    if (!passwordOk) {
      throw new Error('Email ou senha incorretos.');
    }

    // 2. Busca na tabela local do FitFlow
    const userRes = await fitflowPool.query(
      'SELECT * FROM users WHERE email = $1 LIMIT 1',
      [normalizedEmail]
    );

    let localUser = userRes.rows[0];
    if (!localUser) {
      // Se existe globalmente mas não localmente, cria o registro local se for um admin global
      if (authUser.role === 'flowos_admin') {
        const insertRes = await fitflowPool.query(
          `INSERT INTO users (id, token_identifier, name, email, role, organization_id, created_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, 'Admin', null, NOW())
           RETURNING *`,
          [authUser.id.toString(), authUser.username || authUser.email.split('@')[0], authUser.email, 'Admin']
        );
        localUser = insertRes.rows[0];
      } else {
        throw new Error('Sua conta não possui permissão para acessar o FitFlow.');
      }
    }

    // 3. Gera o token JWT unificado do FlowOS
    const token = jwt.sign(
      {
        sub: authUser.id,
        email: authUser.email,
        role: authUser.role,
        app: 'fitflow',
      },
      JWT_SECRET,
      { expiresIn: '24h' }
    );

    return {
      token,
      user: {
        _id: localUser.id,
        email: localUser.email,
        name: localUser.name,
        role: localUser.role.toLowerCase()
      }
    };
  },

  // auth:registerCtOwner — cria uma nova academia (CT) e seu proprietário
  'auth:registerCtOwner': async (req, args) => {
    const { name, email, phone, password, ctName, subdomain } = args;
    const normalizedEmail = email.toLowerCase().trim();
    const normalizedSubdomain = subdomain.toLowerCase().trim();

    // 1. Verifica se já existe globalmente
    const existingAuth = await pool.query(
      'SELECT 1 FROM auth_users WHERE email = $1 LIMIT 1',
      [normalizedEmail]
    );
    if (existingAuth.rows.length > 0) {
      throw new Error('Este e-mail já está cadastrado globalmente.');
    }

    // 2. Verifica se o subdomínio já está em uso localmente
    const existingOrg = await fitflowPool.query(
      'SELECT 1 FROM organizations WHERE subdomain = $1 LIMIT 1',
      [normalizedSubdomain]
    );
    if (existingOrg.rows.length > 0) {
      throw new Error('Este subdomínio já está em uso.');
    }

    // 3. Gera código único do CT
    let ctCode = Math.floor(1000 + Math.random() * 9000).toString();

    // 4. Cria a organização no PostgreSQL do FitFlow
    const orgRes = await fitflowPool.query(
      `INSERT INTO organizations (id, name, slug, owner_name, phone, subdomain, status, ct_code, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, 'active', $6, NOW())
       RETURNING id`,
      [ctName, normalizedSubdomain, name, phone, normalizedSubdomain, ctCode]
    );
    const orgId = orgRes.rows[0].id;

    // 5. Encripta a senha e cria o usuário global auth_users
    const passwordHash = await bcrypt.hash(password, 12);
    const authRes = await pool.query(
      `INSERT INTO auth_users (id, username, email, password_hash, role, active, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, 'fitflow_admin', true, NOW(), NOW())
       RETURNING id`,
      [normalizedEmail.split('@')[0], normalizedEmail, passwordHash]
    );
    const authId = authRes.rows[0].id;

    // 6. Cria o usuário local na tabela do FitFlow
    const userRes = await fitflowPool.query(
      `INSERT INTO users (id, token_identifier, name, email, role, organization_id, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, 'Admin', $4, NOW())
       RETURNING *`,
      [authId.toString(), name, normalizedEmail, orgId]
    );
    const localUser = userRes.rows[0];

    // 7. Adiciona acesso extra no db_guardian
    await pool.query(
      `INSERT INTO user_app_access (id, user_id, app, role, organization_slug, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, 'fitflow', 'fitflow_admin', $2, NOW(), NOW())`,
      [authId, normalizedSubdomain]
    );

    // 8. Gera token
    const token = jwt.sign(
      {
        sub: authId,
        email: normalizedEmail,
        role: 'fitflow_admin',
        app: 'fitflow',
      },
      JWT_SECRET,
      { expiresIn: '24h' }
    );

    return {
      token,
      user: {
        _id: localUser.id,
        email: localUser.email,
        name: localUser.name,
        role: 'admin'
      }
    };
  },

  // categories:createCategory — adiciona uma nova turma
  'categories:createCategory': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { name, description, planId, schedule, time, startTime, endTime, days, modalities, teacher, maxStudents } = args;

    await fitflowPool.query(
      `INSERT INTO categories 
       (id, organization_id, name, description, plan_id, schedule, time, start_time, end_time, days, modalities, teacher, max_students, active, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, true, NOW())`,
      [user.organization_id, name, description, planId, schedule, time, startTime, endTime, days || [], modalities || [], teacher, maxStudents]
    );

    return { success: true };
  },

  // categories:updateCategory — edita uma turma
  'categories:updateCategory': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id, name, description, planId, schedule, time, startTime, endTime, days, modalities, teacher, maxStudents } = args;

    await fitflowPool.query(
      `UPDATE categories SET
         name = $1, description = $2, plan_id = $3, schedule = $4, time = $5, 
         start_time = $6, end_time = $7, days = $8, modalities = $9, teacher = $10, 
         max_students = $11
       WHERE id = $12 AND organization_id = $13`,
      [name, description, planId, schedule, time, startTime, endTime, days || [], modalities || [], teacher, maxStudents, id, user.organization_id]
    );

    return { success: true };
  },

  // categories:deleteCategory — remove uma turma
  'categories:deleteCategory': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id } = args;
    await fitflowPool.query(
      'DELETE FROM categories WHERE id = $1 AND organization_id = $2',
      [id, user.organization_id]
    );

    return { success: true };
  },

  // plans:updateInternalPlan — edita um plano da academia
  'plans:updateInternalPlan': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id, name, priceCents, durationDays, features, active } = args;

    await fitflowPool.query(
      `UPDATE fit_plans SET
         name = $1, price_cents = $2, duration_days = $3, features = $4, active = $5
       WHERE id = $6 AND organization_id = $7`,
      [name, priceCents, durationDays, features || [], active !== false, id, user.organization_id]
    );

    return { success: true };
  },

  // members:createStudent — cadastra um novo aluno
  'members:createStudent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { name, email, phone, cpf, birthDate, planId, categoryId, notes, roles } = args;

    const formattedBirthDate = birthDate ? new Date(birthDate) : null;

    await fitflowPool.query(
      `INSERT INTO members 
       (id, organization_id, name, email, phone, cpf, birth_date, enrollment_date, status, plan_id, category_id, notes, roles, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, NOW(), 'active', $7, $8, $9, $10, NOW(), NOW())`,
      [user.organization_id, name, email, phone, cpf, formattedBirthDate, planId, categoryId, notes, roles || ['student']]
    );

    return { success: true };
  },

  // members:updateStudent — atualiza os dados de um aluno
  'members:updateStudent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id, name, email, phone, cpf, birthDate, planId, categoryId, notes, status, roles } = args;
    const formattedBirthDate = birthDate ? new Date(birthDate) : null;

    await fitflowPool.query(
      `UPDATE members SET
         name = $1, email = $2, phone = $3, cpf = $4, birth_date = $5, plan_id = $6, 
         category_id = $7, notes = $8, status = COALESCE($9, status), roles = COALESCE($10, roles),
         updated_at = NOW()
       WHERE id = $11 AND organization_id = $12`,
      [name, email, phone, cpf, formattedBirthDate, planId, categoryId, notes, status, roles, id, user.organization_id]
    );

    return { success: true };
  },

  // members:deleteStudent — deleta um aluno
  'members:deleteStudent': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { id } = args;
    await fitflowPool.query(
      'DELETE FROM members WHERE id = $1 AND organization_id = $2',
      [id, user.organization_id]
    );

    return { success: true };
  }
};

export const fitflowActions = {
  // plans:createPlan — cria um novo plano (action)
  'plans:createPlan': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { name, priceCents, durationDays, features } = args;

    await fitflowPool.query(
      `INSERT INTO fit_plans (id, organization_id, name, price_cents, duration_days, features, active, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, true, NOW())`,
      [user.organization_id, name, priceCents, durationDays, features || []]
    );

    return { success: true };
  }
};
