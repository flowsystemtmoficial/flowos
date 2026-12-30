// Handlers FitFlow — auth (6 queries, 7 mutations).
// Extraído de routes/fitflow_routes.js (divisão sem mudança de comportamento).

import { prepareFitflowPix } from '../../fitflow_pix.js';
import { fitflowPool } from '../../db_fitflow.js';
import { pool } from '../../db.js';
import { toConvex, getUserEmailFromRequest, JWT_SECRET, getBaseUrl } from '../convex_emu_core.js';
import jwt from 'jsonwebtoken';
import bcrypt from 'bcrypt';
import crypto from 'crypto';
import { createPixPayment } from '../../mercadopago.js';
import { isValidEmail } from '../../lib/email_validator.js';
import { ensureNextMonthlyPayment, syncMemberPaymentStatus, applyMemberMembershipStatus, memberPaymentStatusSql, buildMembersOrderBy, toMemberCreatedAtMs, PAYMENT_PENDING_WINDOW_SQL, PAYMENT_LATE_WINDOW_SQL, getTodayDateOnly } from '../../fitflow_billing_helpers.js';
import { appErrorQueries, appErrorMutations } from '../fitflow_error_logs.js';
import { appClientQueries, appClientMutations } from '../fitflow_app_clients.js';
import { createStudentEventHandlers } from '../fitflow_student_events.js';
import {
  requireFlowosAdmin,
  generateSetupInvoice,
  generateMonthlyInvoice,
  generateMonthlyInvoicesBatch,
  getFitflowSubscription,
  processFitflowInvoicePaid,
  createPixForInvoice,
  getFitflowBillingDashboard,
  listOrganizationsAdmin,
  mapOrgRowForAdmin,
  getOrganizationById,
  getEcosystemPricing,
} from '../../fitflow_fga_billing_helpers.js';
import {
  onboardFitflowCt,
  getOnboardingChecklistForOrg,
  updateOnboardingChecklistItem,
  ONBOARDING_CHECKLIST_TEMPLATE,
} from '../../fitflow_ct_onboarding.js';
import {
  ensureFitNotificationsTable,
  listFitNotificationsForEmail,
  countUnreadFitNotifications,
  markAllFitNotificationsRead,
  syncBillingNotificationsForMember,
  triggerOrgBillingReminders,
  countBillingRemindersSentToday,
  notifyAdminsNewStudent,
  notifyAdminsPaymentPaid,
  syncAdminBillingDigest,
} from '../../fitflow_notifications.js';
import {
  listBracketDivisionsForEvent,
  getBracketForDivision,
  generateBracketForDivision,
  generateAllBracketsForEvent,
  setBracketMatchResult,
  setBracketMatchCompetitor,
  deleteBracketForDivision,
  deleteAllBracketsForEvent,
  getPublicBracketsForEvent,
  findAthleteBracket,
  assertEventAccess,
  enrichBracket,
  mapRegistrationLookup,
  sanitizeBracketJson,
  fetchEventRegistrationsRaw,
} from '../../lib/bracket_service.js';
import {
  normalizeUuidList,
  parseFitflowBirthDate,
  memberIsInstructor,
  memberIsAdmin,
  memberIsStudent,
  PLATFORM_PLAN_LIMITS,
  normalizePlatformPlanName,
  getPlatformPlanLimits,
  getOrganizationPlatformPlan,
  countActiveStudentsForOrg,
  countActiveInstructorsForOrg,
  assertStudentQuotaAvailable,
  assertInstructorQuotaAvailable,
  mapFitInvoiceForClient,
  memberCanTeachClass,
  ensureOrganizationAdminMemberRecords,
  syncMemberStaffUserRecord,
  syncMemberStudentCategories,
  mapPlanRow,
  planEnrollsInAllCategories,
  listOrganizationCategoryIds,
  resolveMemberCategoryIds,
  syncAllCategoriesPlanMembers,
  enrollAllCategoriesPlanMembersInCategory,
  syncInstructorCategories,
  fetchCategoryNamesByIds,
  resolveMemberCategoryNames,
  mapCategoryListRow,
  listActiveCategories,
  generateTempPassword,
  INSTRUCTOR_ADMIN_MODULES,
  resolveAdminModules,
  adminModulesMatch,
  syncAdminModulesIfNeeded,
  getAdminModules,
  assertModuleAccess,
  assertRestrictedWriteAccess,
  assertEventsWriteAccess,
  assertMemberWriteAccess,
  buildUploadUrl,
  createStoreOrderWithPayment,
  mapStoreOrderForAdmin,
  assertCategoryWriteAccess,
  canViewMemberBilling,
  stripMemberFinancialFields,
  upsertFitflowUserForAuth,
  findFitflowLocalUser,
  findMemberByEmailAndOrg,
  syncLocalUserForOrganization,
  resolveUserRoleFromMember,
  hasRestrictedAdminAccess,
  assertCanManageEventLifecycle,
  ensureMemberAppAccess,
  syncMemberUsername,
  updateMemberPassword,
  isFlowosGlobalAdminFromReq,
  resolveOrgIdFromSlug,
  applyActingOrganization,
  requirePaymentAccess,
  getFitflowUser,
  resolveMemberBillingAmounts,
  ensureInitialMonthlyPayment,
  formatDateOnly,
  normalizeDateOnlyInput,
  mapPaymentForClient,
  assertMemberInOrg,
  applyPartnershipApproved,
  clearPartnership,
  resolveOpemEvent,
  resolveOpemMemberOrg,
  isOpemEventTitle,
  resolveMemberOrgForEvent,
  mapPriceLotRow,
  computeLotAvailability,
  fetchEventPriceLots,
  pickCurrentLot,
  resolveAuthEmailFromIdentifier,
  isProvisionalPhoneEmail,
  isSyntheticMemberEmail,
  publicMemberEmail,
  generateUsernameFromName,
  allocateUniqueUsername,
  buildMemberAuthEmail,
  isUsernameTaken,
  suggestAvailableUsernames,
  studentEventQueries,
  studentEventMutations,
  studentEventActions,
} from './helpers.js';

export const authQueries = {

  // auth:checkLoginStatus — verifica se o e-mail está cadastrado e se possui múltiplas contas
  'auth:checkLoginStatus': async (req, args) => {
    const { email } = args;
    const normalizedEmail = await resolveAuthEmailFromIdentifier(email);
    if (!normalizedEmail) {
      return { exists: false, multiple: false, accounts: [] };
    }
    const subdomain = args.subdomain || req.headers['x-org-slug'] || null;
    const isFitflowMain = !subdomain || subdomain === 'fitflow';

    // Se temos um subdomínio específico (White Label), primeiro verificamos se a organização existe
    let targetOrgId = null;
    if (!isFitflowMain) {
      const orgRes = await fitflowPool.query(
        'SELECT id FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
        [subdomain.trim()]
      );
      if (orgRes.rows.length === 0) {
        return { exists: false, multiple: false, accounts: [] };
      }
      targetOrgId = orgRes.rows[0].id;
    }

    // 1. Verifica se existe o usuário global auth_users
    const authRes = await pool.query(
      'SELECT id, role FROM auth_users WHERE email = $1 LIMIT 1',
      [normalizedEmail]
    );

    if (authRes.rows.length === 0) {
      return { exists: false, multiple: false, accounts: [] };
    }

    const authUser = authRes.rows[0];
    const accountsMap = new Map();

    // A. Busca da tabela `users` (colaboradores/admins locais)
    let usersQuery = `
      SELECT u.organization_id, u.role, o.name as ct_name, o.subdomain 
      FROM users u 
      JOIN organizations o ON u.organization_id = o.id 
      WHERE u.email = $1
    `;
    let queryParams = [normalizedEmail];
    if (targetOrgId) {
      usersQuery += ' AND u.organization_id = $2';
      queryParams.push(targetOrgId);
    }
    const usersRes = await fitflowPool.query(usersQuery, queryParams);

    for (const row of usersRes.rows) {
      if (row.organization_id) {
        const key = `${row.organization_id}_${row.role}`;
        accountsMap.set(key, {
          ctName: row.ct_name,
          role: row.role === 'Admin' ? 'admin' : 'instructor',
          subdomain: row.subdomain,
        });
      }
    }

    // B. Busca da tabela `members` (alunos)
    let membersQuery = `
      SELECT m.organization_id, m.roles, o.name as ct_name, o.subdomain 
      FROM members m 
      JOIN organizations o ON m.organization_id = o.id 
      WHERE m.email = $1
    `;
    let memberParams = [normalizedEmail];
    if (targetOrgId) {
      membersQuery += ' AND m.organization_id = $2';
      memberParams.push(targetOrgId);
    }
    const membersRes = await fitflowPool.query(membersQuery, memberParams);

    for (const row of membersRes.rows) {
      if (row.organization_id) {
        const roles = row.roles || ['student'];
        const rolesArray = Array.isArray(roles) ? roles : [roles];
        for (const role of rolesArray) {
          const key = `${row.organization_id}_${role}`;
          accountsMap.set(key, {
            ctName: row.ct_name,
            role: role,
            subdomain: row.subdomain,
          });
        }
      }
    }

    const accounts = Array.from(accountsMap.values());

    // Fallback: se existe globalmente mas não localmente (pode ser o admin do FlowOS)
    if (accounts.length === 0 && authUser.role === 'flowos_admin') {
      let orgRes;
      if (targetOrgId) {
        orgRes = await fitflowPool.query('SELECT name, subdomain FROM organizations WHERE id = $1 LIMIT 1', [targetOrgId]);
      } else {
        orgRes = await fitflowPool.query('SELECT name, subdomain FROM organizations LIMIT 1');
      }
      if (orgRes.rows.length > 0) {
        accounts.push({
          ctName: orgRes.rows[0].name,
          role: 'admin',
          subdomain: orgRes.rows[0].subdomain,
        });
      }
    }

    return {
      exists: accounts.length > 0,
      multiple: accounts.length > 1,
      accounts: accounts,
    };
  },


  // auth:me — retorna o contexto do usuário logado
  'auth:me': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return null;

    // Busca de forma resiliente, sincronizando se necessário
    const user = await getFitflowUser(req);
    if (!user) return null;

    // Busca dados do aluno/membro se houver (sempre no CT do usuário logado)
    const memberRes = await fitflowPool.query(
      `SELECT id, birth_date as "birthDate", plan_id as "planId", category_id as "categoryId", roles
       FROM members
       WHERE LOWER(email) = $1 AND organization_id = $2
       LIMIT 1`,
      [email.toLowerCase().trim(), user.organization_id]
    );
    const member = memberRes.rows[0] || null;

    if (member && user.organization_id) {
      const rolesArray = Array.isArray(member.roles) ? member.roles : [member.roles || 'student'];
      const { expectedModules, needsSync } = syncAdminModulesIfNeeded(user, rolesArray);
      if (needsSync) {
        await fitflowPool.query(
          'UPDATE users SET admin_modules = $1 WHERE id = $2',
          [expectedModules, user.id]
        );
        user.admin_modules = expectedModules;
      }
    }

    let ctName = undefined;
    let ctLogoUrl = undefined;
    let ctBusinessType = 'academia';
    let ctPlatformPlan = 'basico';
    let ctPrimaryColor = null;    // Cor primária white label da organização
    let ctSecondaryColor = null;  // Cor secundária white label da organização
    const orgId = user.organization_id || user.organizationId;
    if (orgId) {
      const ctRes = await fitflowPool.query(
        `SELECT name, logo_url as "logoUrl", business_type as "businessType",
                platform_plan as "platformPlan",
                primary_color as "primaryColor",
                secondary_color as "secondaryColor",
                subdomain, slug
         FROM organizations WHERE id = $1 LIMIT 1`,
        [orgId]
      );
      const ct = ctRes.rows[0];
      if (ct) {
        // Verifica isolamento por White Label se aplicável
        const orgSlugFromHeader = req.headers['x-org-slug'] || null;
        if (orgSlugFromHeader && orgSlugFromHeader !== 'fitflow') {
          if (ct.subdomain !== orgSlugFromHeader && ct.slug !== orgSlugFromHeader) {
            console.warn(`[FitFlow Auth] Bloqueando acesso de ${user.email} (Org: ${ct.slug}) na White Label: ${orgSlugFromHeader}`);
            return null;
          }
        }
        ctName = ct.name;
        ctLogoUrl = ct.logoUrl;
        ctBusinessType = ct.businessType || 'academia';
        ctPlatformPlan = ct.platformPlan || 'basico';
        ctPrimaryColor = ct.primaryColor || null;
        ctSecondaryColor = ct.secondaryColor || null;
      }
    }

    let userRole = resolveUserRoleFromMember(user, member);

    return {
      _id: user.id,
      name: user.name,
      email: user.email,
      role: userRole, // frontend espera em minúsculas
      adminModules: user.admin_modules || null,
      ctId: orgId,
      ctName,
      ctLogoUrl,
      ctBusinessType,
      platformPlan: ctPlatformPlan,
      // Cores de marca da organização white label.
      // Quando nulas, o app usa as cores padrão injetadas via --dart-define no build.
      ctPrimaryColor,
      ctSecondaryColor,
      memberId: member?.id,
      memberBirthDate: member?.birthDate ? new Date(member.birthDate).getTime() : undefined,
      memberPlanId: member?.planId,
      memberCategoryId: member?.categoryId,
      onboardingCompleted: !!(member && member.birthDate && member.planId && member.categoryId),
    };
  },


  // api:getUserContext — retorna contexto do usuário para o header do FitFlow
  'api:getUserContext': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user) return null;

    const orgId = user.organization_id || user.organizationId;
    const memberRow = orgId
      ? await findMemberByEmailAndOrg(user.email, orgId)
      : null;

    const photoUrl =
      (memberRow && memberRow.photo_url) || user.photo_url || null;

    const member = {
      id: memberRow ? memberRow.id : user.id,
      name: user.name || (memberRow ? memberRow.name : 'Administrador'),
      email: user.email,
      photoUrl: photoUrl,
      avatarUrl: photoUrl,
      phone: user.phone || (memberRow ? memberRow.phone : ''),
      instagram: user.instagram || (memberRow ? memberRow.instagram : ''),
      bio: user.bio || (memberRow ? memberRow.bio : ''),
      specialty: user.specialty || (memberRow ? memberRow.specialty : ''),
      whatsapp: memberRow ? (memberRow.whatsapp || '') : '',
      modalities: memberRow ? (memberRow.modalities || []) : [],
    };

    return {
      user: {
        id: user.id,
        name: user.name,
        email: user.email,
        photoUrl: photoUrl,
        avatarUrl: photoUrl,
      },
      member,
    };
  },


  // api:listAllFitflowUsersAdmin — lista todos os usuários do Fitflow para o painel de Operações / Triforce
  'api:listAllFitflowUsersAdmin': async (req, args) => {
    try {
      const usersRes = await fitflowPool.query(`
        SELECT u.id, u.email, u.role, u.active, u.created_at, u.name, u.phone, u.photo_url,
               u.organization_id, o.name as organization_name, o.subdomain as organization_slug,
               'team' as source_table
        FROM users u
        LEFT JOIN organizations o ON u.organization_id = o.id
        ORDER BY u.created_at DESC
      `);

      const membersRes = await fitflowPool.query(`
        SELECT m.id, m.email, m.roles, m.active, m.created_at, m.name, m.phone, m.whatsapp,
               m.photo_url, m.organization_id, m.plan_name, m.payment_status,
               o.name as organization_name, o.subdomain as organization_slug,
               'member' as source_table
        FROM members m
        LEFT JOIN organizations o ON m.organization_id = o.id
        ORDER BY m.created_at DESC
      `);

      const orgsRes = await fitflowPool.query(`
        SELECT id, name, subdomain, business_type
        FROM organizations
        ORDER BY name ASC
      `);

      const usersMap = new Map();

      for (const row of usersRes.rows) {
        const email = (row.email || '').toLowerCase().trim();
        const key = `${email}_${row.organization_id || 'no_org'}`;
        usersMap.set(key, {
          id: row.id,
          name: row.name || email.split('@')[0],
          email: row.email,
          phone: row.phone || '',
          role: row.role || 'Admin',
          userType: row.role === 'Admin' ? 'admin' : (row.role === 'Instructor' ? 'instructor' : 'manager'),
          organizationId: row.organization_id,
          organizationName: row.organization_name || 'Sem CT Vinculado',
          organizationSlug: row.organization_slug || '',
          active: row.active !== false,
          createdAt: row.created_at,
          photoUrl: row.photo_url || null,
          planName: null,
          paymentStatus: 'regular',
        });
      }

      for (const row of membersRes.rows) {
        const email = (row.email || '').toLowerCase().trim();
        const key = `${email}_${row.organization_id || 'no_org'}`;
        const roles = Array.isArray(row.roles) ? row.roles : [row.roles || 'student'];
        const isInstructor = roles.some(r => ['instructor', 'instrutor', 'professor'].includes(String(r).toLowerCase()));
        const isAdmin = roles.some(r => ['admin', 'owner', 'dono'].includes(String(r).toLowerCase()));
        const userType = isAdmin ? 'admin' : (isInstructor ? 'instructor' : 'student');

        if (usersMap.has(key)) {
          const existing = usersMap.get(key);
          if (!existing.phone && (row.phone || row.whatsapp)) {
            existing.phone = row.whatsapp || row.phone;
          }
          if (row.plan_name) existing.planName = row.plan_name;
          if (row.payment_status) existing.paymentStatus = row.payment_status;
        } else {
          usersMap.set(key, {
            id: row.id,
            name: row.name || email.split('@')[0] || 'Aluno FitFlow',
            email: row.email || '',
            phone: row.whatsapp || row.phone || '',
            role: userType === 'admin' ? 'Admin' : (userType === 'instructor' ? 'Instrutor' : 'Aluno'),
            userType: userType,
            organizationId: row.organization_id,
            organizationName: row.organization_name || 'Sem CT Vinculado',
            organizationSlug: row.organization_slug || '',
            active: row.active !== false,
            createdAt: row.created_at,
            photoUrl: row.photo_url || null,
            planName: row.plan_name || null,
            paymentStatus: row.payment_status || 'regular',
          });
        }
      }

      const allUsers = Array.from(usersMap.values());

      return {
        users: allUsers,
        total: allUsers.length,
        adminsCount: allUsers.filter(u => u.userType === 'admin' || u.userType === 'manager').length,
        instructorsCount: allUsers.filter(u => u.userType === 'instructor').length,
        studentsCount: allUsers.filter(u => u.userType === 'student').length,
        organizations: orgsRes.rows,
      };
    } catch (e) {
      console.error('[FitFlowRoutes] Erro em api:listAllFitflowUsersAdmin:', e.message);
      return {
        users: [],
        total: 0,
        adminsCount: 0,
        instructorsCount: 0,
        studentsCount: 0,
        organizations: [],
      };
    }
  },


  // api:getFitflowUserOrganizationAdmin — retorna a organização do usuário logado/administrado
  'api:getFitflowUserOrganizationAdmin': async (req, args) => {
    const { email } = args;
    if (!email) throw new Error('E-mail é obrigatório.');
    const targetEmail = email.toLowerCase().trim();
    let fitUser = null;
    let orgId = null;

    const userRes = await fitflowPool.query(
      'SELECT id, organization_id, admin_modules, admin_modules_custom FROM users WHERE LOWER(email) = $1 LIMIT 1',
      [targetEmail]
    );
    if (userRes.rows.length > 0) {
      fitUser = userRes.rows[0];
      orgId = fitUser.organization_id;
    }

    if (!orgId) {
      const authRes = await pool.query(
        'SELECT organization_slug FROM auth_users WHERE LOWER(email) = $1 LIMIT 1',
        [targetEmail]
      );
      const slug = authRes.rows[0]?.organization_slug;
      if (slug) {
        const orgBySlug = await fitflowPool.query(
          'SELECT id FROM organizations WHERE LOWER(subdomain) = $1 OR LOWER(slug) = $1 LIMIT 1',
          [slug.toLowerCase().trim()]
        );
        if (orgBySlug.rows.length > 0) {
          orgId = orgBySlug.rows[0].id;
        }
      }
    }

    if (!orgId) {
      return null;
    }

    const orgRes = await fitflowPool.query(
      'SELECT id, name, subdomain, slug, business_type, platform_plan FROM organizations WHERE id = $1 LIMIT 1',
      [orgId]
    );
    if (orgRes.rows.length === 0) {
      return null;
    }
    const org = orgRes.rows[0];
    const memberRes = await fitflowPool.query(
      'SELECT roles FROM members WHERE LOWER(email) = $1 AND organization_id = $2 LIMIT 1',
      [targetEmail, orgId]
    );
    const rawRoles = memberRes.rows[0]?.roles || null;
    return {
      id: org.id,
      name: org.name,
      slug: org.subdomain || org.slug,
      businessType: org.business_type || 'academia',
      platformPlan: org.platform_plan || 'basico',
      fitflowUserId: fitUser?.id || null,
      memberRoles: Array.isArray(rawRoles) ? rawRoles : (rawRoles ? [rawRoles] : null),
      adminModules: fitUser?.admin_modules || null,
      adminModulesCustom: !!fitUser?.admin_modules_custom,
    };
  },


  // api:getFitflowOrganizationInvoices — FGA visualiza o histórico de faturamento de um CT do FitFlow
  'api:getFitflowOrganizationInvoices': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId } = args;
    if (!organizationId) throw new Error('organizationId é obrigatório.');
    const invoicesRes = await fitflowPool.query(
      'SELECT * FROM fit_invoices WHERE organization_id = $1 ORDER BY created_at DESC',
      [organizationId]
    );
    return invoicesRes.rows.map(mapFitInvoiceForClient);
  },
};

export const authMutations = {


  // auth:login — autenticação por e-mail/usuário + senha
  'auth:login': async (req, args) => {
    const { email, password } = args;
    const normalizedEmail = await resolveAuthEmailFromIdentifier(email);
    if (!normalizedEmail) {
      throw new Error('Usuário ou senha incorretos.');
    }
    const subdomain = args.subdomain || req.headers['x-org-slug'] || null;
    const isFitflowMain = !subdomain || subdomain === 'fitflow';

    // 1. Busca na tabela global auth_users
    const authRes = await pool.query(
      'SELECT * FROM auth_users WHERE email = $1 LIMIT 1',
      [normalizedEmail]
    );

    if (authRes.rows.length === 0) {
      throw new Error('Usuário ou senha incorretos.');
    }

    const authUser = authRes.rows[0];
    const passwordOk = await bcrypt.compare(password, authUser.password_hash);
    if (!passwordOk) {
      throw new Error('Usuário ou senha incorretos.');
    }

    let targetOrgId = null;
    if (!isFitflowMain) {
      const orgRes = await fitflowPool.query(
        'SELECT id FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
        [subdomain.trim()]
      );
      if (orgRes.rows.length === 0) {
        throw new Error('Organização não encontrada.');
      }
      targetOrgId = orgRes.rows[0].id;
    }

    // 2. Busca na tabela local do FitFlow (escopada ao CT quando white-label)
    let localUser = await findFitflowLocalUser({
      normalizedEmail,
      authId: authUser.id,
      organizationId: targetOrgId,
    });

    if (!localUser && targetOrgId) {
      localUser = await syncLocalUserForOrganization({
        authUser,
        normalizedEmail,
        organizationId: targetOrgId,
      });
    }

    if (!localUser && !targetOrgId) {
      localUser = await findFitflowLocalUser({
        normalizedEmail,
        authId: authUser.id,
        organizationId: null,
      });
    }

    if (!localUser) {
      // Se existe globalmente mas não localmente, cria o registro local se for um admin global
      if (authUser.role === 'flowos_admin') {
        await upsertFitflowUserForAuth({
          authId: authUser.id,
          normalizedEmail,
          organizationId: null,
          name: authUser.username || authUser.email.split('@')[0],
          adminModules: null,
          username: authUser.username,
          role: 'Admin',
        });
        localUser = await findFitflowLocalUser({
          normalizedEmail,
          authId: authUser.id,
          organizationId: null,
        });
      } else {
        if (targetOrgId) {
          throw new Error('Sua conta não possui permissão para acessar esta organização.');
        } else {
          throw new Error('Sua conta não possui permissão para acessar o FitFlow.');
        }
      }
    }

    // Sincroniza admin_modules para instrutores cadastrados antes da correção de permissões
    const activeOrgId = localUser?.organization_id || targetOrgId;
    if (localUser && activeOrgId) {
      const syncMember = await findMemberByEmailAndOrg(normalizedEmail, activeOrgId);
      if (syncMember) {
        const roles = syncMember.roles || ['student'];
        const rolesArray = Array.isArray(roles) ? roles : [roles];
        const { expectedModules, needsSync } = syncAdminModulesIfNeeded(localUser, rolesArray);
        if (needsSync) {
          await fitflowPool.query(
            'UPDATE users SET admin_modules = $1 WHERE id = $2',
            [expectedModules, localUser.id]
          );
          localUser.admin_modules = expectedModules;
        }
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

    const memberRow = activeOrgId
      ? await findMemberByEmailAndOrg(normalizedEmail, activeOrgId)
      : null;
    const userRole = resolveUserRoleFromMember(localUser, memberRow);

    return {
      token,
      user: {
        _id: localUser.id,
        email: localUser.email,
        name: localUser.name,
        role: userRole,
        adminModules: localUser.admin_modules || null,
      }
    };
  },


  // auth:register — cadastra um novo aluno no FitFlow
  'auth:register': async (req, args) => {
    const { name, email, phone, password, ctCode, subdomain, planId, categoryId, whatsapp, modalities, isInstructor } = args;
    if (isInstructor === true) {
      const err = new Error('Cadastro de instrutor não é permitido. Solicite ao administrador do CT.');
      err.statusCode = 403;
      throw err;
    }

    const phoneDigits = String(phone || '').replace(/\D/g, '');
    if (phoneDigits.length < 10) {
      const err = new Error('Informe um telefone válido com DDD.');
      err.statusCode = 400;
      throw err;
    }

    const hasEmail = email && String(email).trim().includes('@');
    // Sem e-mail no chat: e-mail provisório até o onboarding; username vem do nome
    const normalizedEmail = hasEmail
      ? String(email).toLowerCase().trim()
      : `${phoneDigits}@phone.fitflow.local`;
    const username = await allocateUniqueUsername(name);

    // 1. Verifica conflito de e-mail / telefone provisório
    const existingAuth = await pool.query(
      'SELECT 1 FROM auth_users WHERE email = $1 LIMIT 1',
      [normalizedEmail]
    );
    if (existingAuth.rows.length > 0) {
      const err = new Error(hasEmail
        ? 'Este e-mail já está cadastrado.'
        : 'Este telefone já está cadastrado. Faça login ou use outro número.');
      err.statusCode = 409;
      throw err;
    }

    // 2. Busca a organização local (CT)
    let org = null;
    if (ctCode) {
      const orgRes = await fitflowPool.query(
        'SELECT * FROM organizations WHERE ct_code = $1 LIMIT 1',
        [ctCode.trim()]
      );
      org = orgRes.rows[0];
    } else if (subdomain) {
      const orgRes = await fitflowPool.query(
        'SELECT * FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
        [subdomain.toLowerCase().trim()]
      );
      org = orgRes.rows[0];
    }

    if (!org) {
      const err = new Error('Academia/CT não encontrado.');
      err.statusCode = 404;
      throw err;
    }

    // E-mail de alguém da equipe sem login não pode ser reivindicado pelo cadastro público.
    const staffEmail = await fitflowPool.query(
      `SELECT 1 FROM members
       WHERE organization_id = $1 AND LOWER(email) = $2
         AND roles::text[] && ARRAY['admin','owner','dono','instructor','instrutor','professor']::text[]
       LIMIT 1`,
      [org.id, normalizedEmail]
    );
    if (staffEmail.rows.length > 0) {
      const err = new Error('Este e-mail já está cadastrado nesta academia. Fale com a secretaria.');
      err.statusCode = 409;
      throw err;
    }

    // Telefone já matriculado neste CT?
    const phoneTaken = await fitflowPool.query(
      `SELECT 1 FROM members
       WHERE organization_id = $1
         AND regexp_replace(COALESCE(phone, ''), '\\D', '', 'g') = $2
       LIMIT 1`,
      [org.id, phoneDigits]
    );
    if (phoneTaken.rows.length > 0) {
      const err = new Error('Este telefone já está cadastrado nesta academia. Faça login ou fale com a secretaria.');
      err.statusCode = 409;
      throw err;
    }

    // 3. Cria o usuário global auth_users
    const passwordHash = await bcrypt.hash(password, 12);
    const authRes = await pool.query(
      `INSERT INTO auth_users (username, email, password_hash, role, app, active, needs_password_change, created_at, updated_at)
       VALUES ($1, $2, $3, 'fitflow_user', 'fitflow', true, false, NOW(), NOW())
       RETURNING id`,
      [username, normalizedEmail, passwordHash]
    );
    const authId = authRes.rows[0].id;

    // 4–5. Cria membro e usuário local no FitFlow
    const birthDateValue = parseFitflowBirthDate(args.birthDate);
    const memberRoles = isInstructor ? ['instructor'] : ['student'];
    const adminModules = resolveAdminModules(memberRoles);

    const localUserRes = await fitflowPool.query(
      `INSERT INTO users (id, token_identifier, name, email, role, organization_id, admin_modules, username, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, 'Employee', $4, $5, $6, NOW())
       RETURNING *`,
      [authId.toString(), name, normalizedEmail, org.id, adminModules, username]
    );
    const localUser = localUserRes.rows[0];

    // Cria o registro de membro/aluno no FitFlow
    const memberInsert = await fitflowPool.query(
      `INSERT INTO members (id, organization_id, name, email, phone, whatsapp, modalities, status, plan_id, category_id, birth_date, roles, payment_status, final_amount, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, 'active', $7, $8, $9, $10, 'paid', 0, NOW(), NOW())
       RETURNING id`,
      [org.id, name, normalizedEmail, phone, whatsapp || phone || null, JSON.stringify(modalities || []), planId || null, categoryId || null, birthDateValue, memberRoles]
    );

    if (!isInstructor) {
      notifyAdminsNewStudent({
        organizationId: org.id,
        studentName: name,
        studentId: memberInsert.rows[0]?.id,
      }).catch((err) => console.error('[FitFlow Notif] novo aluno (register):', err.message));
    }

    // 6. Cria a permissão na tabela global user_app_access
    await pool.query(
      `INSERT INTO user_app_access (user_id, app, role, organization_slug, created_at)
       VALUES ($1, 'fitflow', 'fitflow_user', $2, NOW())`,
      [authId, org.subdomain]
    );

    // 7. Gera token JWT
    const token = jwt.sign(
      {
        sub: authId,
        email: normalizedEmail,
        role: 'fitflow_user',
        app: 'fitflow',
      },
      JWT_SECRET,
      { expiresIn: '24h' }
    );

    return {
      token,
      user: {
        _id: localUser.id,
        email: normalizedEmail,
        name: name,
        username,
        role: 'fitflow_user',
        needsEmail: !hasEmail,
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

    // 5. Encripta a senha e cria o usuário global auth_users (id é SERIAL e gerado pelo PG)
    const passwordHash = await bcrypt.hash(password, 12);
    const authRes = await pool.query(
      `INSERT INTO auth_users (username, email, password_hash, role, active, created_at, updated_at)
       VALUES ($1, $2, $3, 'fitflow_admin', true, NOW(), NOW())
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

    // 7. Adiciona acesso extra no db_guardian (id é SERIAL, sem updated_at no schema)
    await pool.query(
      `INSERT INTO user_app_access (user_id, app, role, organization_slug, created_at)
       VALUES ($1, 'fitflow', 'fitflow_admin', $2, NOW())`,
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


  // api:updateFitflowOrganizationBusinessType — atualiza o segmento de negócio da organização no FitFlow
  'api:updateFitflowOrganizationBusinessType': async (req, args) => {
    const { organizationId, businessType } = args;
    if (!organizationId || !businessType) {
      throw new Error('ID da organização e tipo de negócio são obrigatórios.');
    }
    const validTypes = ['academia', 'martial_arts'];
    if (!validTypes.includes(businessType)) {
      throw new Error('Tipo de negócio inválido.');
    }
    console.log(`[Convex Emu] Updating business type for FitFlow org ${organizationId} -> ${businessType}`);
    await fitflowPool.query(
      'UPDATE organizations SET business_type = $1 WHERE id = $2',
      [businessType, organizationId]
    );
    return { success: true };
  },


  // api:updateFitflowOrganizationPlan — FGA altera o plano de plataforma de um CT do FitFlow
  'api:updateFitflowOrganizationPlan': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId, plan } = args;
    if (!organizationId || !plan) {
      throw new Error('ID da organização e plano são obrigatórios.');
    }
    const allowedPlans = ['basico', 'growth', 'pro', 'white-label'];
    if (!allowedPlans.includes(plan)) {
      throw new Error('Plano inválido.');
    }
    await fitflowPool.query(
      'UPDATE organizations SET platform_plan = $1 WHERE id = $2',
      [plan, organizationId]
    );
    return { success: true, platformPlan: plan };
  },


  // api:updateFitflowUserAdminModules — FGA libera/restringe módulos do Command Center para um usuário do FitFlow
  'api:updateFitflowUserAdminModules': async (req, args) => {
    requireFlowosAdmin(req);
    let { userId, email, modules, useDefault } = args;
    if (!userId && email) {
      const uRes = await fitflowPool.query('SELECT id FROM users WHERE LOWER(email) = $1 LIMIT 1', [String(email).toLowerCase().trim()]);
      if (uRes.rows.length > 0) userId = uRes.rows[0].id;
    }
    if (!userId) throw new Error('userId ou email é obrigatório.');

    if (useDefault) {
      const userRes = await fitflowPool.query(
        'SELECT organization_id, email FROM users WHERE id = $1 LIMIT 1',
        [userId]
      );
      if (userRes.rows.length === 0) throw new Error('Usuário não encontrado.');
      const { organization_id: orgId, email } = userRes.rows[0];
      const memberRes = orgId
        ? await fitflowPool.query(
            'SELECT roles FROM members WHERE LOWER(email) = $1 AND organization_id = $2 LIMIT 1',
            [String(email).toLowerCase().trim(), orgId]
          )
        : { rows: [] };
      const rawRoles = memberRes.rows[0]?.roles || 'student';
      const rolesArray = Array.isArray(rawRoles) ? rawRoles : [rawRoles];
      const resolvedModules = resolveAdminModules(rolesArray);
      await fitflowPool.query(
        'UPDATE users SET admin_modules = $1, admin_modules_custom = FALSE WHERE id = $2',
        [resolvedModules, userId]
      );
      return { success: true, adminModules: resolvedModules, adminModulesCustom: false };
    }

    const normalizedModules = Array.isArray(modules) && modules.length > 0 ? modules : null;
    await fitflowPool.query(
      'UPDATE users SET admin_modules = $1, admin_modules_custom = TRUE WHERE id = $2',
      [normalizedModules, userId]
    );
    return { success: true, adminModules: normalizedModules, adminModulesCustom: true };
  },


  // pushNotifications:registerDeviceToken — registra token FCM do dispositivo (web/mobile)
  'pushNotifications:registerDeviceToken': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email || !args.deviceToken) return { ok: false };

    const user = await getFitflowUser(req);
    const platform = args.platform || 'unknown';
    let userRole = 'user';
    if (user?.organization_id) {
      const memberRes = await fitflowPool.query(
        'SELECT roles FROM members WHERE email = $1 AND organization_id = $2 LIMIT 1',
        [email, user.organization_id]
      );
      const roles = memberRes.rows[0]?.roles || [];
      const rolesArray = Array.isArray(roles) ? roles : [roles];
      if (rolesArray.some((r) => ['instructor', 'instrutor', 'professor'].includes(String(r).toLowerCase()))) {
        userRole = 'instructor';
      } else if (rolesArray.some((r) => ['student', 'aluno'].includes(String(r).toLowerCase()))) {
        userRole = 'student';
      } else if (rolesArray.some((r) => ['admin', 'owner', 'dono'].includes(String(r).toLowerCase()))) {
        userRole = 'admin';
      }
    }

    await fitflowPool.query(
      `INSERT INTO fit_device_tokens (user_email, organization_id, device_token, platform, user_role, updated_at)
       VALUES ($1, $2, $3, $4, $5, NOW())
       ON CONFLICT (user_email, device_token)
       DO UPDATE SET platform = EXCLUDED.platform, user_role = EXCLUDED.user_role, organization_id = EXCLUDED.organization_id, updated_at = NOW()`,
      [email, user?.organization_id || null, args.deviceToken, platform, userRole]
    );

    return { ok: true, role: userRole };
  },
};
