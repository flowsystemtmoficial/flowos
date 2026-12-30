// Handlers FitFlow — organizations (15 queries, 7 mutations).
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

export const organizationsQueries = {


  // cts:getMyCT — retorna os detalhes do CT ativo
  'cts:getMyCT': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return null;

    const ctRes = await fitflowPool.query(
      'SELECT * FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    if (!ctRes.rows[0]) return null;
    const { mercadopago_access_token: _segredo, mercadopago_refresh_token: _renovacao, ...ct } = ctRes.rows[0];
    return toConvex(ct);
  },


  // unidades:getCtByCode — busca um CT pelo seu código numérico
  'unidades:getCtByCode': async (req, args) => {
    const { code } = args;
    if (!code) throw new Error('Código do CT é obrigatório.');
    const res = await fitflowPool.query(
      'SELECT id, name, slug, subdomain, address, status, ct_code as "ctCode", modalities FROM organizations WHERE ct_code = $1 LIMIT 1',
      [code.trim()]
    );
    if (res.rows.length === 0) return null;
    return toConvex(res.rows[0]);
  },


  // unidades:getCtBySlug — busca um CT pelo seu slug/subdomain
  'unidades:getCtBySlug': async (req, args) => {
    const { slug } = args;
    if (!slug) throw new Error('Slug do CT é obrigatório.');
    const res = await fitflowPool.query(
      `SELECT id, name, slug, subdomain, address, status, ct_code as "ctCode", modalities,
              logo_url, instagram, primary_color, secondary_color
       FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1`,
      [slug.trim().toLowerCase()]
    );
    if (res.rows.length === 0) return null;
    return toConvex(res.rows[0]);
  },



  // organizations:list — lista todas as organizações do FitFlow (para o admin do FGA)
  'organizations:list': async (req, args) => {
    const { rows } = await fitflowPool.query('SELECT * FROM organizations ORDER BY created_at DESC');
    return rows.map(r => ({
      _id: r.id,
      name: r.name,
      slug: r.slug || r.subdomain,
      primaryColor: r.primary_color,
      secondaryColor: r.secondary_color,
      logoUrl: r.logo_url,
      appName: r.app_name,
      packageId: r.package_id,
      versionName: r.version_name,
      versionCode: r.version_code,
      serverUrl: r.server_url,
      loginVideoUrl: r.login_video_url,
      status: r.status,
      platformPlan: r.platform_plan,
      lifecycleStatus: r.lifecycle_status || 'active',
      created_at: r.created_at
    }));
  },


  'fitflow:saasReport': async (req) => {
    requireFlowosAdmin(req);
    const qFit = (sql, params = []) => fitflowPool.query(sql, params).then(r => r.rows).catch(() => []);
    const qGlobal = (sql, params = []) => pool.query(sql, params).then(r => r.rows).catch(() => []);

    const [
      orgs,
      membersStats,
      membersByOrg,
      paymentsByStatus,
      paymentsMonthly,
      paymentsByOrg,
      invoicesByStatus,
      installsByPlatform,
      errorsLast7d,
      recentErrors,
      otaReleases,
    ] = await Promise.all([
      qFit(`SELECT id, name, COALESCE(slug, subdomain) AS slug, status, platform_plan, COALESCE(lifecycle_status, 'active') AS lifecycle_status, app_name, package_id, version_name, version_code, primary_color, logo_url, login_video_url, created_at FROM organizations ORDER BY created_at DESC`),
      qFit(`SELECT COUNT(*)::int AS total, COUNT(*) FILTER (WHERE status='active')::int AS active, COUNT(*) FILTER (WHERE COALESCE(roles::text,'') ILIKE '%student%' OR roles IS NULL)::int AS students, COUNT(*) FILTER (WHERE COALESCE(roles::text,'') ~* 'instructor|teacher|professor')::int AS instructors, COUNT(*) FILTER (WHERE COALESCE(roles::text,'') ~* 'admin|owner')::int AS admins FROM members`),
      qFit(`SELECT organization_id, COUNT(*)::int AS total, COUNT(*) FILTER (WHERE status='active')::int AS active FROM members GROUP BY organization_id`),
      qFit(`SELECT status, COUNT(*)::int AS count, COALESCE(SUM(amount_cents), 0)::float8 / 100.0 AS total_reais FROM payments GROUP BY status`),
      qFit(`SELECT to_char(date_trunc('month', created_at), 'YYYY-MM') AS month, COUNT(*)::int AS count, COALESCE(SUM(CASE WHEN status IN ('paid','confirmed','received','completed') THEN amount_cents ELSE 0 END), 0)::float8 / 100.0 AS paid_reais, COALESCE(SUM(amount_cents), 0)::float8 / 100.0 AS total_reais FROM payments WHERE created_at >= date_trunc('month', now()) - interval '5 months' GROUP BY 1 ORDER BY 1 ASC`),
      qFit(`SELECT organization_id, COUNT(*)::int AS payments_count, COALESCE(SUM(CASE WHEN status IN ('paid','confirmed','received','completed') THEN amount_cents ELSE 0 END), 0)::float8 / 100.0 AS paid_reais FROM payments GROUP BY organization_id`),
      qFit(`SELECT status, COUNT(*)::int AS count, COALESCE(SUM(amount_cents), 0)::float8 / 100.0 AS total_reais FROM fit_invoices GROUP BY status`),
      qFit(`SELECT channel AS platform, COUNT(*)::int AS total FROM fit_app_clients GROUP BY channel`),
      qGlobal(`SELECT COUNT(*)::int AS total FROM app_error_logs WHERE app_flavor IN ('fitflow','fit_flow') AND created_at >= now() - interval '7 days'`),
      qGlobal(`SELECT id, message, screen, platform, app_version, created_at FROM app_error_logs WHERE app_flavor IN ('fitflow','fit_flow') ORDER BY created_at DESC LIMIT 15`),
      qGlobal(`SELECT slug, version_name, version_code, updated_at FROM android_ota_releases ORDER BY updated_at DESC LIMIT 30`),
    ]);

    const memMap = new Map(membersByOrg.map(r => [String(r.organization_id), r]));
    const payMap = new Map(paymentsByOrg.map(r => [String(r.organization_id), r]));

    const organizations = orgs.map(o => {
      const m = memMap.get(String(o.id)) || {};
      const p = payMap.get(String(o.id)) || {};
      return {
        ...o,
        membersTotal: Number(m.total || 0),
        membersActive: Number(m.active || 0),
        paymentsCount: Number(p.payments_count || 0),
        paidReais: Number(p.paid_reais || 0),
      };
    });

    return {
      generatedAt: new Date().toISOString(),
      summary: {
        totalOrganizations: organizations.length,
        activeOrganizations: organizations.filter(o => o.lifecycle_status === 'active' && o.status !== 'inactive').length,
        members: membersStats[0] || { total: 0, active: 0, students: 0, instructors: 0, admins: 0 },
        paymentsByStatus,
        invoicesByStatus,
        installsByPlatform,
        errorsLast7d: Number(errorsLast7d[0]?.total || 0),
      },
      paymentsMonthly,
      organizations,
      recentErrors,
      otaReleases,
    };
  },


  'organizations:listAdmin': async (req, args) => {
    requireFlowosAdmin(req);
    return listOrganizationsAdmin();
  },


  'organizations:getAdmin': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId } = args;
    if (!organizationId) throw new Error('organizationId é obrigatório.');
    const org = await getOrganizationById(organizationId);
    if (!org) return null;
    const sub = await getFitflowSubscription(organizationId);
    const invoicesRes = await fitflowPool.query(
      `SELECT * FROM fit_invoices WHERE organization_id = $1 ORDER BY created_at DESC LIMIT 50`,
      [organizationId]
    );
    const invoices = invoicesRes.rows.map((row) => {
      const item = toConvex(row);
      item.amount = (row.amount_cents || 0) / 100;
      item.invoiceType = row.invoice_type || 'upgrade';
      item.dueDate = row.due_date;
      item.referenceMonth = row.reference_month;
      item.payoutDestination = row.payout_destination;
      return item;
    });
    return {
      ...mapOrgRowForAdmin(org, { subscription: sub }),
      invoices,
    };
  },


  'organizations:getOnboardingChecklist': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId } = args;
    if (!organizationId) throw new Error('organizationId é obrigatório.');
    return getOnboardingChecklistForOrg(organizationId);
  },


  'organizations:getOnboardingChecklistTemplate': async (req) => {
    requireFlowosAdmin(req);
    return { items: ONBOARDING_CHECKLIST_TEMPLATE };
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






  // cts:getPublicById — dados públicos mínimos do CT (telão, loja, site)
  'cts:getPublicById': async (req, args) => {
    const { ctId } = args;
    if (!ctId) return null;
    const res = await fitflowPool.query(
      `SELECT id, name, slug, subdomain, logo_url, instagram, address, status,
              primary_color, secondary_color
       FROM organizations WHERE id = $1 LIMIT 1`,
      [ctId]
    );
    if (!res.rows.length) return null;
    return toConvex(res.rows[0]);
  },


  // cts:getStaticPixConfig
  'cts:getStaticPixConfig': async (req, args) => {
    return { enabled: false };
  },


  // cts:getMyCTLandingPage
  'cts:getMyCTLandingPage': async (req, args) => {
    return null;
  },


  // cts:getMercadoPagoStatus — verifica se as credenciais do Mercado Pago estão salvas e retorna a chave pública
  'cts:getMercadoPagoStatus': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');
    const res = await fitflowPool.query(
      'SELECT mercadopago_access_token, mercadopago_public_key FROM organizations WHERE id = $1 LIMIT 1',
      [user.organization_id]
    );
    const org = res.rows[0];
    return {
      configured: !!(org && org.mercadopago_access_token),
      publicKey: org ? org.mercadopago_public_key : null
    };
  },


  // cts:getMercadoPagoOAuthUrl — retorna a URL de autorização OAuth do Mercado Pago
  'cts:getMercadoPagoOAuthUrl': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');
    const clientId = process.env.MP_CLIENT_ID || '4778400429392372';
    const redirectUri = encodeURIComponent('https://api.fgaos.com.br/webhook/mercadopago/oauth');
    return `https://auth.mercadopago.com/authorization?client_id=${clientId}&response_type=code&platform_id=mp&state=${user.organization_id}&redirect_uri=${redirectUri}`;
  },
};

export const organizationsMutations = {



  // organizations:updateBranding — atualiza identidade e branding (admin FGA)
  'organizations:updateBranding': async (req, args) => {
    requireFlowosAdmin(req);
    const {
      organizationId, name, slug, ownerName, phone, businessType,
      primaryColor, secondaryColor, logoUrl,
      appName, packageId, versionName, versionCode, serverUrl, loginVideoUrl
    } = args;
    if (!organizationId) {
      throw new Error('ID da organização é obrigatório.');
    }
    
    const fields = [];
    const values = [];
    let idx = 1;

    if (name !== undefined) {
      fields.push(`name = $${idx++}`);
      values.push(name);
    }
    if (slug !== undefined) {
      const cleanSlug = slug.toLowerCase().trim();
      fields.push(`slug = $${idx++}`);
      values.push(cleanSlug);
      fields.push(`subdomain = $${idx++}`);
      values.push(cleanSlug);
    }
    if (ownerName !== undefined) {
      fields.push(`owner_name = $${idx++}`);
      values.push(ownerName);
    }
    if (phone !== undefined) {
      fields.push(`phone = $${idx++}`);
      values.push(phone);
    }
    if (businessType !== undefined) {
      fields.push(`business_type = $${idx++}`);
      values.push(businessType);
    }
    if (primaryColor !== undefined) {
      fields.push(`primary_color = $${idx++}`);
      values.push(primaryColor);
    }
    if (secondaryColor !== undefined) {
      fields.push(`secondary_color = $${idx++}`);
      values.push(secondaryColor);
    }
    if (logoUrl !== undefined) {
      fields.push(`logo_url = $${idx++}`);
      values.push(logoUrl);
    }
    if (appName !== undefined) {
      fields.push(`app_name = $${idx++}`);
      values.push(appName);
    }
    if (packageId !== undefined) {
      fields.push(`package_id = $${idx++}`);
      values.push(packageId);
    }
    if (versionName !== undefined) {
      fields.push(`version_name = $${idx++}`);
      values.push(versionName);
    }
    if (versionCode !== undefined) {
      fields.push(`version_code = $${idx++}`);
      values.push(versionCode);
    }
    if (serverUrl !== undefined) {
      fields.push(`server_url = $${idx++}`);
      values.push('https://api.fgaos.com.br');
    }
    if (loginVideoUrl !== undefined) {
      fields.push(`login_video_url = $${idx++}`);
      values.push(loginVideoUrl);
    }

    if (fields.length === 0) return { success: true };

    values.push(organizationId);
    const queryStr = `UPDATE organizations SET ${fields.join(', ')} WHERE id = $${idx}`;
    await fitflowPool.query(queryStr, values);
    return { success: true };
  },


  // cts:updateCT — atualiza as configurações do CT/organização ativa
  'cts:updateCT': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const fieldsToUpdate = [];
    const values = [];
    let placeholderIndex = 1;

    // Mapeamento dos campos do Convex para o snake_case do Postgres
    const fieldMapping = {
      name: 'name',
      ownerName: 'owner_name',
      phone: 'phone',
      subdomain: 'subdomain',
      description: 'description',
      logoUrl: 'logo_url',
      primaryColor: 'primary_color',
      secondaryColor: 'secondary_color',
      address: 'address',
      status: 'status',
      modalities: 'modalities',
      customTargetAudiences: 'custom_target_audiences',
      facialAttendanceEnabled: 'facial_attendance_enabled',
      eventsEnabled: 'events_enabled',
      storeEnabled: 'store_enabled',
      siteEnabled: 'site_enabled',
      sponsorsEnabled: 'sponsors_enabled',
      couponsEnabled: 'coupons_enabled',
      googleMapsUrl: 'google_maps_url',
      instagram: 'instagram',
      facebook: 'facebook',
      youtube: 'youtube',
      email: 'email',
      foundedYear: 'founded_year',
      customDomain: 'custom_domain',
      customDomainStatus: 'custom_domain_status'
    };

    for (const [convexKey, postgresCol] of Object.entries(fieldMapping)) {
      if (args[convexKey] !== undefined) {
        fieldsToUpdate.push(`${postgresCol} = $${placeholderIndex}`);
        values.push(args[convexKey]);
        placeholderIndex++;
      }
    }

    if (fieldsToUpdate.length === 0) {
      return { success: true };
    }

    // Adiciona o ID da organização no final dos parâmetros para a cláusula WHERE
    values.push(user.organization_id);
    const queryStr = `
      UPDATE organizations 
      SET ${fieldsToUpdate.join(', ')} 
      WHERE id = $${placeholderIndex}
    `;

    await fitflowPool.query(queryStr, values);
    return { success: true };
  },


  // organizations:create — cria uma nova organização no FitFlow
  'organizations:updateLifecycle': async (req, args) => {
    requireFlowosAdmin(req);
    const {
      organizationId,
      lifecycleStatus,
      lifecycleNotes,
      contractedMonthlyCents,
      setupFeeCents,
      billingDay,
      pilotEndsAt,
      status,
    } = args;
    if (!organizationId) throw new Error('organizationId é obrigatório.');

    const sets = [];
    const values = [];
    let idx = 1;

    const addSet = (col, val) => {
      sets.push(`${col} = $${idx++}`);
      values.push(val);
    };

    if (lifecycleStatus !== undefined) {
      addSet('lifecycle_status', lifecycleStatus);
      if (lifecycleStatus === 'closed') {
        addSet('closed_at', new Date());
        addSet('status', 'inactive');
      } else if (lifecycleStatus === 'active' || lifecycleStatus === 'pilot' || lifecycleStatus === 'partnership') {
        addSet('status', 'active');
        if (lifecycleStatus === 'active' || lifecycleStatus === 'partnership') addSet('closed_at', null);
      }
      if (lifecycleStatus === 'partnership') {
        addSet('setup_fee_cents', 0);
        addSet('contracted_monthly_cents', 0);
        addSet('adhesion_paid_at', null);
      }
    }
    if (lifecycleNotes !== undefined) addSet('lifecycle_notes', lifecycleNotes);
    if (contractedMonthlyCents !== undefined) addSet('contracted_monthly_cents', contractedMonthlyCents);
    if (setupFeeCents !== undefined) addSet('setup_fee_cents', setupFeeCents);
    if (billingDay !== undefined) addSet('billing_day', billingDay);
    if (pilotEndsAt !== undefined) addSet('pilot_ends_at', pilotEndsAt || null);
    if (status !== undefined) addSet('status', status);

    if (sets.length === 0) throw new Error('Nenhum campo para atualizar.');

    values.push(organizationId);
    await fitflowPool.query(
      `UPDATE organizations SET ${sets.join(', ')} WHERE id = $${idx}`,
      values
    );
    const org = await getOrganizationById(organizationId);
    return mapOrgRowForAdmin(org);
  },


  'organizations:onboardCt': async (req, args) => onboardFitflowCt(req, args),


  'organizations:updateOnboardingChecklist': async (req, args) => {
    requireFlowosAdmin(req);
    const { organizationId, itemId, done } = args;
    if (!organizationId || !itemId) throw new Error('organizationId e itemId são obrigatórios.');
    return updateOnboardingChecklistItem(organizationId, itemId, done);
  },


  'organizations:create': async (req, args) => {
    const { name, slug, businessType } = args;
    if (!name || !slug) {
      throw new Error('Nome e Slug da organização são obrigatórios.');
    }
    const normalizedSlug = slug.toLowerCase().trim();
    const normalizedBusinessType = businessType || 'academia';

    // Verifica se já existe uma organização com esse slug
    const existingOrg = await fitflowPool.query(
      'SELECT id FROM organizations WHERE slug = $1 OR subdomain = $1 LIMIT 1',
      [normalizedSlug]
    );

    if (existingOrg.rows.length > 0) {
      // Se já existe, atualiza o businessType dela e retorna o ID existente
      await fitflowPool.query(
        'UPDATE organizations SET business_type = $1 WHERE id = $2',
        [normalizedBusinessType, existingOrg.rows[0].id]
      );
      return { success: true, id: existingOrg.rows[0].id };
    }

    const ctCode = Math.floor(1000 + Math.random() * 9000).toString();

    const insertOrgRes = await fitflowPool.query(
      `INSERT INTO organizations (id, name, slug, owner_name, subdomain, status, ct_code, business_type, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $2, 'active', $4, $5, NOW())
       RETURNING id`,
      [name, normalizedSlug, 'Administrador', ctCode, normalizedBusinessType]
    );

    console.log(`[FitFlow] Organização ${normalizedSlug} (${normalizedBusinessType}) criada manualmente pelo painel admin.`);
    const orgId = insertOrgRes.rows[0].id;
    const pricing = await getEcosystemPricing();
    await fitflowPool.query(
      `UPDATE organizations SET setup_fee_cents = $1, contracted_monthly_cents = $2, lifecycle_status = 'pilot' WHERE id = $3`,
      [pricing.setupCents, pricing.monthlyCents, orgId]
    );
    try {
      await generateSetupInvoice(orgId);
    } catch (e) {
      console.error('[FitFlow] Erro ao gerar fatura de adesão:', e.message);
    }
    return { success: true, id: orgId };
  },


  // cts:updateMercadoPagoCredentials — atualiza as credenciais do Mercado Pago de uma organização
  'cts:updateMercadoPagoCredentials': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado');
    const { accessToken, publicKey } = args;
    await fitflowPool.query(
      'UPDATE organizations SET mercadopago_access_token = $1, mercadopago_public_key = $2 WHERE id = $3',
      [accessToken, publicKey, user.organization_id]
    );
    return { success: true };
  },
};
