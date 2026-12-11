import { barberPool } from '../db_barber.js';
import { pool } from '../db.js';
import { fitflowPool } from '../db_fitflow.js';
import { toConvex, getBarberUserFromRequest, getUserEmailFromRequest, getAppFlavorFromRequest, isTrackerAdmin } from './convex_emu_core.js';
import { generateFirstInstallationInvoice } from '../billing_helpers.js';
import { createPixPayment } from '../mercadopago.js';
import { isValidEmail } from '../lib/email_validator.js';

// ─── Helpers de billing para BarberFlow ────────────────────────────────────────

/**
 * Garante que um gt_client exista para o email do usuário barber.
 * Faz upsert se necessário e retorna o ID do cliente.
 */
async function upsertBarberGtClient(email, displayName) {
  const existing = await pool.query(
    'SELECT id, name FROM gt_clients WHERE email = $1 LIMIT 1',
    [email]
  );
  if (existing.rows.length > 0) {
    return existing.rows[0].id;
  }
  const tempDoc = `GT_${email.split('@')[0]}_${Math.floor(1000 + Math.random() * 9000)}`.substring(0, 20);
  const result = await pool.query(
    `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, created_at, updated_at)
     VALUES (uuid_generate_v4(), $1, $2, $3, '', 'active', 'BarberFlow user', NOW(), NOW())
     RETURNING id`,
    [displayName || email.split('@')[0], tempDoc, email]
  );
  console.log(`[BarberBilling] gt_client criado automaticamente para ${email}`);
  return result.rows[0].id;
}

/**
 * Mapeia nome de plano para string de enum que o Flutter entende.
 */
const PLAN_AMOUNT = {
  basic:   39.90,
  premium: 79.90,
};
const PLAN_ENUM = {
  basic:   'AgendaOsPlan.appointmentsOnly',
  premium: 'AgendaOsPlan.allAccess',
};

async function checkPlanExpiry(email) {
  if (!email) return;
  const result = await pool.query(
    'SELECT agenda_os_paid_until FROM auth_users WHERE email = $1 LIMIT 1',
    [email.toLowerCase().trim()]
  );
  if (result.rows.length > 0 && result.rows[0].agenda_os_paid_until) {
    const paidUntil = new Date(result.rows[0].agenda_os_paid_until).getTime();
    if (paidUntil < Date.now()) {
      const err = new Error('Sua assinatura do AgendaOS expirou. Por favor, acesse a tela de planos para reativar.');
      err.statusCode = 403;
      throw err;
    }
  }
}

function mapBarberOrganizationRow(r) {
  return {
    _id: r.id,
    name: r.name,
    slug: r.slug,
    created_at: r.created_at,
    logoUrl: r.logo_url || '',
    primaryColor: r.primary_color || '#00F0FF',
    secondaryColor: r.secondary_color || '#0B0C10',
    appName: r.app_name || r.name,
    packageId: r.package_id || `com.barberflow.${r.slug}_app`,
    versionName: r.version_name || '1.0.0',
    versionCode: r.version_code ?? 1,
    loginVideoUrl: r.login_video_url || '',
  };
}

// Garantir colunas de whitelabel na tabela organizations
barberPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS subdomain VARCHAR(100)').catch(err => {
  console.error('[BarberFlow Server] Erro ao garantir coluna subdomain em organizations:', err.message);
});
barberPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS app_name VARCHAR(100)').catch(err => {
  console.error('[BarberFlow Server] Erro ao garantir coluna app_name em organizations:', err.message);
});
barberPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS package_id VARCHAR(100)').catch(err => {
  console.error('[BarberFlow Server] Erro ao garantir coluna package_id em organizations:', err.message);
});
barberPool.query("ALTER TABLE organizations ADD COLUMN IF NOT EXISTS primary_color VARCHAR(7) DEFAULT '#00F0FF'").catch(err => {
  console.error('[BarberFlow Server] Erro ao garantir coluna primary_color em organizations:', err.message);
});
barberPool.query("ALTER TABLE organizations ADD COLUMN IF NOT EXISTS secondary_color VARCHAR(7) DEFAULT '#0B0C10'").catch(err => {
  console.error('[BarberFlow Server] Erro ao garantir coluna secondary_color em organizations:', err.message);
});
barberPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS logo_url VARCHAR(512)').catch(err => {
  console.error('[BarberFlow Server] Erro ao garantir coluna logo_url em organizations:', err.message);
});
barberPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS login_video_url VARCHAR(512)').catch(err => {
  console.error('[BarberFlow Server] Erro ao garantir coluna login_video_url em organizations:', err.message);
});
barberPool.query("ALTER TABLE organizations ADD COLUMN IF NOT EXISTS version_name VARCHAR(20) DEFAULT '1.0.0'").catch(err => {
  console.error('[BarberFlow Server] Erro ao garantir coluna version_name em organizations:', err.message);
});
barberPool.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS version_code INTEGER DEFAULT 1').catch(err => {
  console.error('[BarberFlow Server] Erro ao garantir coluna version_code em organizations:', err.message);
});

export const barberQueries = {
  'api:getUserContext': async (req, args) => {
    const appFlavor = getAppFlavorFromRequest(req);
    const email = await getUserEmailFromRequest(req);
    if (!email) {
      const err = new Error('Não autenticado.');
      err.statusCode = 401;
      throw err;
    }
    console.log(`[Convex Emu] Context requested for: ${email} (flavor: ${appFlavor})`);

    // BarberFlow: busca contexto no db_barberflow
    if (appFlavor === 'fitflow') {
      // 1. Busca na tabela local do Fitflow
      const userRes = await fitflowPool.query(
        'SELECT id, name, email, role, organization_id as "organizationId", photo_url, phone, username, instagram, bio, specialty FROM users WHERE email = $1 LIMIT 1',
        [email]
      );
      const user = userRes.rows[0];
      if (!user) {
        // Fallback para auth_users se não estiver no fitflow local
        const authUserRes = await pool.query(
          'SELECT id, username, photo_url, role FROM auth_users WHERE email = $1 LIMIT 1',
          [email]
        );
        if (authUserRes.rows.length > 0) {
          const authRow = authUserRes.rows[0];
          return {
            user: {
              _id: authRow.id.toString(),
              name: authRow.username || email.split('@')[0],
              email: email,
              phone: '',
              photoUrl: authRow.photo_url || null,
              role: authRow.role || 'Client',
            },
            member: null,
            organization: null
          };
        }
        return { user: null, organization: null };
      }

      // 2. Busca o CT (organização)
      let organization = null;
      if (user.organizationId) {
        const ctRes = await fitflowPool.query(
          'SELECT id, name, slug, subdomain, logo_url, business_type FROM organizations WHERE id = $1 LIMIT 1',
          [user.organizationId]
        );
        const ct = ctRes.rows[0];
        if (ct) {
          organization = {
            _id: ct.id,
            name: ct.name,
            slug: ct.slug || ct.subdomain,
            logoUrl: ct.logo_url || null,
            businessType: ct.business_type || 'academia'
          };
        }
      }

      // 3. Busca na tabela de members
      const memberRes = await fitflowPool.query(
        'SELECT id, name, email, phone, photo_url, birth_date as "birthDate", plan_id as "planId", category_id as "categoryId", gender FROM members WHERE email = $1 LIMIT 1',
        [email]
      );
      const member = memberRes.rows[0];

      const finalPhotoUrl = user.photo_url || member?.photo_url || null;

      return {
        user: {
          _id: user.id,
          name: user.name,
          email: user.email,
          phone: user.phone || member?.phone || '',
          username: user.username || '',
          role: user.role,
          photoUrl: finalPhotoUrl,
        },
        member: member ? {
          _id: member.id,
          name: member.name,
          email: member.email,
          phone: member.phone || '',
          photoUrl: finalPhotoUrl,
          birthDate: member.birthDate ? new Date(member.birthDate).getTime() : undefined,
          planId: member.planId,
          categoryId: member.categoryId,
          gender: member.gender,
        } : null,
        organization: organization
      };
    }

    if (appFlavor === 'barberflow') {
      if (email.toLowerCase().trim() === 'douglas@flowos.com') {
        console.log('[Convex Emu] Retornando Mock Expirado do Douglas para teste local.');
        return {
          user: {
            _id: 'douglas_mock_id',
            name: 'Douglas',
            email: 'douglas@flowos.com',
            phone: '(11) 99999-9999',
            username: 'douglas',
            role: 'Admin',
            photoUrl: null,
            agendaOsPlan: 'AgendaOsPlan.appointmentsOnly',
            agendaOsPaidUntil: new Date(Date.now() - 86400000).toISOString(),
            agendaOsPlanExpired: true,
            needsPasswordChange: false
          },
          member: {
            _id: 'douglas_member_mock_id',
            name: 'Douglas',
            email: 'douglas@flowos.com',
            phone: '',
            username: 'douglas',
            role: 'dono',
            photoUrl: null
          },
          organization: {
            _id: 'douglas_org_mock_id',
            name: 'Barbearia do Douglas',
            slug: 'barbearia-douglas',
            businessType: 'barber',
            isFallback: false
          }
        };
      }
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser) {
        const authUserRes = await pool.query(
          'SELECT id, username, photo_url, agenda_os_plan, agenda_os_paid_until, role FROM auth_users WHERE email = $1 LIMIT 1',
          [email]
        );
        if (authUserRes.rows.length > 0) {
          const authRow = authUserRes.rows[0];
          let displayName = email.split('@')[0];
          displayName = displayName.charAt(0).toUpperCase() + displayName.slice(1);
          if (authRow.username) {
            displayName = authRow.username.charAt(0).toUpperCase() + authRow.username.slice(1);
          }

          let gtClient = null;
          try {
            const gtClientRes = await pool.query(
              'SELECT name, phone, photo_url, primary_tracker_id FROM gt_clients WHERE LOWER(email) = LOWER($1) LIMIT 1',
              [email]
            );
            gtClient = gtClientRes.rows[0] || null;
          } catch (_) {}

          const finalName = () => {
            if (gtClient && gtClient.name && !gtClient.name.includes('@')) return gtClient.name;
            return displayName;
          };

          return {
            user: {
              _id: authRow.id.toString(),
              name: finalName(),
              email: email,
              phone: gtClient?.phone || '',
              username: authRow.username || '',
              role: authRow.role || 'Client',
              photoUrl: gtClient?.photo_url || authRow.photo_url || null,
              primaryTrackerId: gtClient?.primary_tracker_id || null,
              agendaOsPlan: authRow.agenda_os_plan || 'AgendaOsPlan.appointmentsOnly',
              agendaOsPaidUntil: authRow.agenda_os_paid_until || null,
              agendaOsPlanExpired: authRow.agenda_os_paid_until ? (new Date(authRow.agenda_os_paid_until).getTime() < Date.now()) : false,
              needsPasswordChange: false
            },
            member: null,
            organization: null
          };
        }
        return { user: null, organization: null };
      }

      let displayName = barberUser.email.split('@')[0];
      displayName = displayName.charAt(0).toUpperCase() + displayName.slice(1);
      
      let authRow = {};
      try {
        const authUserRes = await pool.query(
          'SELECT id, username, photo_url, agenda_os_plan, agenda_os_paid_until FROM auth_users WHERE email = $1 LIMIT 1',
          [barberUser.email]
        );
        if (authUserRes.rows.length > 0) {
          authRow = authUserRes.rows[0];
          if (authRow.username) {
            displayName = authRow.username.charAt(0).toUpperCase() + authRow.username.slice(1);
          }
        }
      } catch (_) {}

      // Busca na tabela members do BarberFlow
      let m = null;
      try {
        const memberRes = await barberPool.query('SELECT * FROM members WHERE email = $1 LIMIT 1', [barberUser.email]);
        m = memberRes.rows[0] || null;
      } catch (_) {}

      // Busca na tabela gt_clients do Tracker (global) para obter nome completo, telefone e foto
      let gtClient = null;
      try {
        const gtClientRes = await pool.query(
          'SELECT name, phone, photo_url, primary_tracker_id FROM gt_clients WHERE LOWER(email) = LOWER($1) LIMIT 1',
          [barberUser.email]
        );
        gtClient = gtClientRes.rows[0] || null;
      } catch (_) {}

      const finalName = (u) => {
        if (u && u.name && !u.name.includes('@')) return u.name;
        if (m && m.name && !m.name.includes('@')) return m.name;
        if (gtClient && gtClient.name && !gtClient.name.includes('@')) return gtClient.name;
        return displayName;
      };

      const finalPhone = m?.phone || gtClient?.phone || '';
      const finalPhotoUrl = m?.photo_url || gtClient?.photo_url || authRow.photo_url || null;

      if (barberUser.orgId) {
        const orgRes = await barberPool.query('SELECT * FROM organizations WHERE id = $1 LIMIT 1', [barberUser.orgId]);
        const org = orgRes.rows[0] || null;
        
        let u = null;
        try {
          const userRes = await barberPool.query('SELECT * FROM users WHERE email = $1 LIMIT 1', [barberUser.email]);
          u = userRes.rows[0] || null;
        } catch (_) {}

        const userObj = {
          _id: u ? u.id : (authRow.id?.toString() || null),
          name: finalName(u),
          email: barberUser.email,
          phone: finalPhone,
          username: u?.username || authRow.username || m?.username || '',
          role: u ? u.role : barberUser.role,
          photoUrl: finalPhotoUrl,
          agendaOsPlan: authRow.agenda_os_plan || 'AgendaOsPlan.appointmentsOnly',
          agendaOsPaidUntil: authRow.agenda_os_paid_until || null,
          agendaOsPlanExpired: authRow.agenda_os_paid_until ? (new Date(authRow.agenda_os_paid_until).getTime() < Date.now()) : false,
          needsPasswordChange: u ? (u.needs_password_change || false) : false
        };

        const memberObj = m ? {
          _id: m.id,
          name: m.name,
          email: m.email,
          phone: m.phone || '',
          username: m.username || authRow.username || '',
          role: m.role,
          photoUrl: m.photo_url || authRow.photo_url || null,
        } : null;

        return {
          user: userObj,
          member: memberObj,
          organization: org ? { _id: org.id, name: org.name, slug: org.slug, businessType: org.business_type || 'barber', isFallback: u === null } : null
        };
      } else {
        const userObj = {
          _id: authRow.id?.toString() || null,
          name: finalName(null),
          email: barberUser.email,
          phone: finalPhone,
          username: authRow.username || m?.username || '',
          role: barberUser.role,
          photoUrl: finalPhotoUrl,
          agendaOsPlan: authRow.agenda_os_plan || 'AgendaOsPlan.appointmentsOnly',
          agendaOsPaidUntil: authRow.agenda_os_paid_until || null,
          agendaOsPlanExpired: authRow.agenda_os_paid_until ? (new Date(authRow.agenda_os_paid_until).getTime() < Date.now()) : false,
          needsPasswordChange: false
        };

        const memberObj = m ? {
          _id: m.id,
          name: m.name,
          email: m.email,
          phone: m.phone || '',
          username: m.username || authRow.username || '',
          role: m.role,
          photoUrl: m.photo_url || authRow.photo_url || null,
        } : null;

        return {
          user: userObj,
          member: memberObj,
          organization: null
        };
      }
    } else if (await isTrackerAdmin(email)) {
      const authUserRes = await pool.query(
        'SELECT id, username, photo_url, agenda_os_plan FROM auth_users WHERE email = $1 LIMIT 1',
        [email]
      );
      const authRow     = authUserRes.rows[0] || {};
      const dbUsername  = authRow.username  || '';
      const dbPhotoUrl  = authRow.photo_url || null;

      // Tenta enriquecer com dados do gt_clients (nome completo, telefone e foto)
      let displayName = dbUsername || 'System Admin';
      let phone       = '';
      let photoUrl    = dbPhotoUrl;
      try {
        const clientRes = await pool.query(
          'SELECT name, phone, photo_url FROM gt_clients WHERE email = $1 LIMIT 1',
          [email]
        );
        if (clientRes.rows.length > 0) {
          displayName = clientRes.rows[0].name      || displayName;
          phone       = clientRes.rows[0].phone     || '';
          photoUrl    = photoUrl || clientRes.rows[0].photo_url || null;
        }
      } catch (_) {}

      return {
        user: {
          _id:                 authRow.id?.toString() || '00000000-0000-0000-0000-000000000000',
          name:                displayName,
          username:            dbUsername,
          email:               email,
          phone:               phone,
          role:                'Admin',
          photoUrl:            photoUrl,
          agendaOsPlan:        authRow.agenda_os_plan || 'AgendaOsPlan.allAccess',
          needsPasswordChange: false,
        },
        organization: {
          _id:  '00000000-0000-0000-0000-000000000001',
          name: 'FlowOS Corporation',
          slug: 'flowos',
        }
      };
    } else {
      const clientRes = await pool.query('SELECT * FROM gt_clients WHERE LOWER(email) = LOWER($1) LIMIT 1', [email]);
      if (clientRes.rows.length > 0) {
        const client = clientRes.rows[0];
        const authUserRes = await pool.query('SELECT username, agenda_os_plan FROM auth_users WHERE email = $1 LIMIT 1', [email]);
        const username = authUserRes.rows.length > 0 ? authUserRes.rows[0].username : '';
        const agendaOsPlan = authUserRes.rows.length > 0 ? authUserRes.rows[0].agenda_os_plan : 'AgendaOsPlan.allAccess';
        return {
          user: {
            _id: client.id,
            name: client.name,
            email: client.email,
            phone: client.phone || '',
            username: username || '',
            role: "Client",
            photoUrl: client.photo_url || null,
            agendaOsPlan: agendaOsPlan || 'AgendaOsPlan.allAccess',
            needsPasswordChange: false,
            contractAcceptedAt: client.contract_accepted_at ? new Date(client.contract_accepted_at).getTime() : null,
            contractVersion: client.contract_version || null
          },
          gtClient: toConvex(client),
          organization: {
            _id: "client_org_id",
            name: client.name,
            slug: client.id
          }
        };
      } else {
        const authUserRes = await pool.query('SELECT username, photo_url, agenda_os_plan FROM auth_users WHERE email = $1 LIMIT 1', [email]);
        const username = authUserRes.rows.length > 0 ? authUserRes.rows[0].username : '';
        const photoUrl = authUserRes.rows.length > 0 ? authUserRes.rows[0].photo_url : null;
        const agendaOsPlan = authUserRes.rows.length > 0 ? authUserRes.rows[0].agenda_os_plan : 'AgendaOsPlan.allAccess';
        return {
          user: {
            _id: "fallback_client_id",
            name: username ? (username.charAt(0).toUpperCase() + username.slice(1)) : "Client",
            email: email,
            phone: '',
            username: username || '',
            role: "Client",
            photoUrl: photoUrl || null,
            agendaOsPlan: agendaOsPlan || 'AgendaOsPlan.allAccess',
            needsPasswordChange: false
          },
          organization: null
        };
      }
    }
  },

  'api:getUserPlan': async (req, args) => {
    const { email } = args;
    if (!email) throw new Error('E-mail é obrigatório.');
    const result = await pool.query('SELECT agenda_os_plan FROM auth_users WHERE email = $1 LIMIT 1', [email.toLowerCase().trim()]);
    return result.rows[0]?.agenda_os_plan || 'AgendaOsPlan.allAccess';
  },

  'api:getUserOrganizationAdmin': async (req, args) => {
    const { email } = args;
    if (!email) throw new Error('E-mail é obrigatório.');
    const targetEmail = email.toLowerCase().trim();
    const userRes = await barberPool.query(
      'SELECT id, organization_id FROM users WHERE email = $1 LIMIT 1',
      [targetEmail]
    );
    if (userRes.rows.length === 0) {
      return null;
    }
    const { organization_id: orgId } = userRes.rows[0];
    if (!orgId) {
      return null;
    }
    const orgRes = await barberPool.query(
      'SELECT id, name, slug, business_type FROM organizations WHERE id = $1 LIMIT 1',
      [orgId]
    );
    if (orgRes.rows.length === 0) {
      return null;
    }
    const org = orgRes.rows[0];
    return {
      id: org.id,
      name: org.name,
      slug: org.slug,
      businessType: org.business_type || 'barber'
    };
  },

  'api:getMembers': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) {
      return [];
    } else {
      const result = await barberPool.query(
        'SELECT * FROM members WHERE organization_id = $1 ORDER BY created_at DESC',
        [barberUser.orgId]
      );
      return result.rows.map(r => ({
        _id: r.id,
        name: r.name,
        email: r.email,
        phone: r.phone,
        role: r.role,
        username: r.username,
        photoUrl: r.photo_url || null,
        needsPasswordChange: r.needs_password_change,
        organizationId: r.organization_id,
        commissionPercentage: r.commission_percentage,
        createdAt: r.created_at ? new Date(r.created_at).getTime() : 0
      }));
    }
  },

  'api:getServices': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) {
      return [];
    } else {
      const result = await barberPool.query(
        'SELECT * FROM services WHERE organization_id = $1 ORDER BY created_at DESC',
        [barberUser.orgId]
      );
      return result.rows.map(r => ({
        _id: r.id,
        name: r.name,
        description: r.description,
        priceCents: r.price_cents,
        durationMinutes: r.duration_minutes,
        active: r.active,
        categoryId: r.category_id,
        assignedBarbers: r.assigned_barbers || [],
        photoUrl: r.photo_url,
        organizationId: r.organization_id,
        createdAt: r.created_at ? new Date(r.created_at).getTime() : 0
      }));
    }
  },

  'api:getCategories': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) {
      return [];
    } else {
      const result = await barberPool.query(
        'SELECT * FROM categories WHERE organization_id = $1 ORDER BY name ASC',
        [barberUser.orgId]
      );
      return result.rows.map(r => ({
        _id: r.id,
        name: r.name,
        organizationId: r.organization_id
      }));
    }
  },

  'api:getAppointments': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) {
      return [];
    } else {
      const result = await barberPool.query(
        'SELECT * FROM appointments WHERE organization_id = $1 ORDER BY created_at DESC',
        [barberUser.orgId]
      );
      return result.rows.map(r => ({
        _id: r.id,
        customerName: r.customer_name,
        service: r.service,
        time: r.time,
        barber: r.barber,
        date: r.date,
        organizationId: r.organization_id,
        _creationTime: r.created_at ? new Date(r.created_at).getTime() : 0
      }));
    }
  },

  'api:getTransactions': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) {
      return [];
    } else {
      const result = await barberPool.query(
        'SELECT * FROM transactions WHERE organization_id = $1 ORDER BY date DESC, created_at DESC',
        [barberUser.orgId]
      );
      return result.rows.map(r => ({
        _id: r.id,
        title: r.title,
        type: r.type,
        amountCents: r.amount_cents,
        date: r.date ? new Date(r.date).getTime() : 0,
        memberId: r.member_id,
        category: r.category,
        referenceMonth: r.reference_month,
        paymentDate: r.payment_date ? new Date(r.payment_date).getTime() : null,
        observations: r.observations,
        organizationId: r.organization_id,
        createdAt: r.created_at ? new Date(r.created_at).getTime() : 0
      }));
    }
  },

  'barber_billing:getSubscription': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado.');

    const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
    if (clientRes.rows.length === 0) {
      return { _id: null, status: 'inactive', isFirstAccess: true, hasPendingInvoice: false, daysOverdue: 0, hasInstallationInvoice: false, isBlocked: false };
    }
    const clientId = clientRes.rows[0].id;

    const subRes = await pool.query(
      "SELECT * FROM gt_subscriptions WHERE client_id = $1 AND status = 'active' ORDER BY expires_at DESC LIMIT 1",
      [clientId]
    );
    const sub = subRes.rows.length > 0 ? toConvex(subRes.rows[0]) : null;

    const overdueRes = await pool.query(
      `SELECT due_date FROM gt_invoices WHERE client_id = $1 AND status = 'pending' ORDER BY due_date ASC LIMIT 1`,
      [clientId]
    );
    let isBlocked = false, daysOverdue = 0, hasPendingInvoice = overdueRes.rows.length > 0, pendingDueDate = null;
    if (hasPendingInvoice && overdueRes.rows[0].due_date) {
      const dueDate = new Date(overdueRes.rows[0].due_date);
      const diff = Math.floor((Date.now() - dueDate.getTime()) / 86400000);
      daysOverdue = diff > 0 ? diff : 0;
      isBlocked = diff >= 3;
      pendingDueDate = dueDate.getTime();
    }
    const paidRes = await pool.query(
      "SELECT id FROM gt_invoices WHERE client_id = $1 AND status = 'paid' LIMIT 1", [clientId]
    );
    const isFirstAccess = paidRes.rows.length === 0;
    const firstInvRes = await pool.query(
      "SELECT id FROM gt_invoices WHERE client_id = $1 AND notes LIKE '%barberflow%' ORDER BY created_at DESC LIMIT 1",
      [clientId]
    );
    const hasInstallationInvoice = firstInvRes.rows.length > 0 || hasPendingInvoice;
    if (isFirstAccess) isBlocked = true;

    return sub
      ? { ...sub, isBlocked, daysOverdue, hasPendingInvoice, pendingDueDate, isFirstAccess, hasInstallationInvoice }
      : { _id: null, status: 'inactive', isBlocked, daysOverdue, hasPendingInvoice, pendingDueDate, isFirstAccess, hasInstallationInvoice };
  },

  'barber_billing:getInvoices': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado.');
    const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
    if (clientRes.rows.length === 0) return [];
    const clientId = clientRes.rows[0].id;
    const invRes = await pool.query(
      `SELECT * FROM gt_invoices WHERE client_id = $1 ORDER BY due_date DESC NULLS LAST, created_at DESC`,
      [clientId]
    );
    return invRes.rows.map(row => toConvex(row));
  },

  'api:getLibraryImages': async (req, args) => {
    const result = await barberPool.query(
      'SELECT * FROM service_library_images ORDER BY created_at DESC'
    );
    return result.rows.map(r => ({
      _id: r.id,
      url: r.url,
      name: r.name,
      createdAt: r.created_at ? new Date(r.created_at).getTime() : 0
    }));
  },

  'barber:listOrganizations': async (req, args) => {
    const { rows } = await barberPool.query('SELECT * FROM organizations ORDER BY created_at DESC');
    return rows.map(mapBarberOrganizationRow);
  }
};

export const barberMutations = {
  'api:updateUserPlan': async (req, args) => {
    const { email, plan } = args;
    if (!email || !plan) {
      throw new Error('E-mail e plano são obrigatórios.');
    }
    console.log(`[Convex Emu] Updating Agenda OS plan for user: ${email} -> ${plan}`);
    await pool.query(
      `UPDATE auth_users 
       SET agenda_os_plan = $1, 
           agenda_os_paid_until = COALESCE(
             GREATEST(agenda_os_paid_until, NOW()), 
             NOW()
           ) + INTERVAL '30 days' 
       WHERE email = $2`,
      [plan, email.toLowerCase().trim()]
    );
    return { success: true };
  },
  'api:resetUserAccount': async (req, args) => {
    const { email } = args;
    if (!email) {
      throw new Error('E-mail é obrigatório para resetar a conta.');
    }
    const targetEmail = email.toLowerCase().trim();
    console.log(`[Convex Emu] Resetting account for user: ${targetEmail}`);

    // 1. Busca o usuário local no BarberFlow
    const userRes = await barberPool.query(
      'SELECT id, organization_id FROM users WHERE email = $1 LIMIT 1',
      [targetEmail]
    );

    if (userRes.rows.length > 0) {
      const { id: userId, organization_id: orgId } = userRes.rows[0];

      // 2. Se possuir organização, deleta ela
      if (orgId) {
        await barberPool.query('DELETE FROM appointments WHERE organization_id = $1', [orgId]);
        await barberPool.query('DELETE FROM transactions WHERE organization_id = $1', [orgId]);
        await barberPool.query('DELETE FROM services WHERE organization_id = $1', [orgId]);
        await barberPool.query('DELETE FROM categories WHERE organization_id = $1', [orgId]);
        await barberPool.query('DELETE FROM members WHERE organization_id = $1', [orgId]);
        await barberPool.query('DELETE FROM organizations WHERE id = $1', [orgId]);
      }

      // 3. Deleta o usuário local
      await barberPool.query('DELETE FROM users WHERE id = $1', [userId]);
    }

    // 4. Também removemos os dados da tabela global de membros no BarberFlow
    await barberPool.query('DELETE FROM members WHERE email = $1', [targetEmail]);

    // 5. Limpa a associação de organização na tabela global auth_users
    await pool.query(
      'UPDATE auth_users SET organization_slug = NULL WHERE email = $1',
      [targetEmail]
    );

    return { success: true };
  },
  'api:updateOrganizationBusinessType': async (req, args) => {
    const { organizationId, businessType } = args;
    if (!organizationId || !businessType) {
      throw new Error('ID da organização e tipo de negócio são obrigatórios.');
    }
    const validTypes = ['barber', 'tattoo'];
    if (!validTypes.includes(businessType)) {
      throw new Error('Tipo de negócio inválido.');
    }
    console.log(`[Convex Emu] Updating business type for org ${organizationId} -> ${businessType}`);
    await barberPool.query(
      'UPDATE organizations SET business_type = $1 WHERE id = $2',
      [businessType, organizationId]
    );
    return { success: true };
  },
  'api:createOrganization': async (req, args) => {
    const appFlavor = getAppFlavorFromRequest(req);
    const email = await getUserEmailFromRequest(req) || args.email;
    if (!email) {
      throw new Error("User email is required to create workspace");
    }

    if (appFlavor === 'barberflow') {
      const { name, slug, businessType } = args;
      let orgSlug = slug || name.toLowerCase().replace(/\s+/g, '-').replace(/[^a-z0-9-]/g, '');
      
      // Previne conflitos de slug gerando um sufixo aleatório se já existir no banco
      const slugCheck = await barberPool.query('SELECT id FROM organizations WHERE slug = $1 LIMIT 1', [orgSlug]);
      if (slugCheck.rows.length > 0) {
        orgSlug = `${orgSlug}-${Math.floor(1000 + Math.random() * 9000)}`;
      }
      
      const orgResult = await barberPool.query(
        `INSERT INTO organizations (id, name, slug, ecosystem, business_type, created_at)
         VALUES (uuid_generate_v4(), $1, $2, 'barber_flow', $3, NOW())
         ON CONFLICT (slug) DO UPDATE SET name = $1, business_type = $3
         RETURNING id`,
        [name, orgSlug, businessType || 'barber']
      );
      const orgId = orgResult.rows[0].id;

      // Garante que o usuário existe na tabela users do BarberFlow local
      const existingUser = await barberPool.query('SELECT id FROM users WHERE email = $1 LIMIT 1', [email]);
      if (existingUser.rows.length > 0) {
        await barberPool.query(
          'UPDATE users SET organization_id = $1 WHERE email = $2',
          [orgId, email]
        );
      } else {
        let name = 'Administrador';
        try {
          const clientRes = await pool.query('SELECT name FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
          if (clientRes.rows[0]?.name) {
            name = clientRes.rows[0].name;
          } else {
            const authRes = await pool.query('SELECT username FROM auth_users WHERE email = $1 LIMIT 1', [email]);
            if (authRes.rows[0]?.username) {
              name = authRes.rows[0].username;
            }
          }
        } catch (_) {}

        await barberPool.query(
          `INSERT INTO users (id, organization_id, name, email, role, needs_password_change, created_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, 'Admin', false, NOW())`,
          [orgId, name, email]
        );
      }
      return orgId;
    } else {
      const check = await pool.query('SELECT id FROM gt_clients WHERE email = $1', [email]);
      if (check.rows.length > 0) {
        return check.rows[0].id;
      } else {
        const tempDoc = `GT_${email.split('@')[0]}_${Math.floor(1000 + Math.random() * 9000)}`.substring(0, 20);
        const result = await pool.query(
          `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, created_at, updated_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, '', 'active', '', NOW(), NOW())
           RETURNING id`,
          [args.name, tempDoc, email]
        );
        const newClientId = result.rows[0].id;
        try {
          await generateFirstInstallationInvoice(newClientId);
          console.log(`[Billing] Fatura de instalação automática gerada para ${email}`);
        } catch (genErr) {
          console.error('[Billing] Erro ao gerar fatura de instalação para createOrganization:', genErr.message);
        }
        return newClientId;
      }
    }
  },

  'api:createMember': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    await checkPlanExpiry(barberUser.email);
    const { name, email, phone, role, username, photoUrl, commissionPercentage } = args;
    const targetRole = role || 'barbeiro';

    if (email && !isValidEmail(email)) {
      throw new Error('Informe um e-mail válido.');
    }

    if (targetRole === 'barbeiro') {
      const authRowRes = await pool.query(
        'SELECT agenda_os_plan FROM auth_users WHERE email = $1 LIMIT 1',
        [barberUser.email.toLowerCase().trim()]
      );
      const plan = authRowRes.rows[0]?.agenda_os_plan || 'AgendaOsPlan.allAccess';
      if (plan === 'AgendaOsPlan.appointmentsOnly') {
        const countRes = await barberPool.query(
          "SELECT COUNT(*) FROM members WHERE organization_id = $1 AND role = 'barbeiro'",
          [barberUser.orgId]
        );
        const count = parseInt(countRes.rows[0].count, 10);
        if (count >= 2) {
          throw new Error('Limite de barbeiros atingido. O plano básico permite no máximo 2 barbeiros.');
        }
      }
    }

    const commission = commissionPercentage !== undefined ? commissionPercentage : 50;
    
    const result = await barberPool.query(
      `INSERT INTO members (id, organization_id, name, email, phone, role, username, photo_url, commission_percentage, needs_password_change, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, true, NOW())
       RETURNING id`,
      [barberUser.orgId, name, email || null, phone || null, targetRole, username || null, photoUrl || null, commission]
    );
    const memberId = result.rows[0].id;
    
    if (email) {
      await barberPool.query(
        `INSERT INTO users (id, name, email, role, organization_id, needs_password_change, created_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, true, NOW())
         ON CONFLICT (email) DO UPDATE SET name = $1, organization_id = $4`,
        [name, email, role === 'barbeiro' ? 'Employee' : 'Manager', barberUser.orgId]
      );
      
      const orgRes = await barberPool.query('SELECT slug FROM organizations WHERE id = $1 LIMIT 1', [barberUser.orgId]);
      if (orgRes.rows.length > 0) {
        const orgSlug = orgRes.rows[0].slug;
        const userSlug = email.split('@')[0];
        const bcrypt = (await import('bcrypt')).default;
        const passwordHash = await bcrypt.hash('123456', 12);
        const roleInAuth = role === 'barbeiro' ? 'barber' : 'barber_admin';
        
        await pool.query(
          `INSERT INTO auth_users (username, email, password_hash, role, app, organization_slug, created_by, needs_password_change, active)
           VALUES ($1, $2, $3, $4, 'barberflow', $5, $6, true, true)
           ON CONFLICT (email) DO NOTHING`,
          [userSlug, email, passwordHash, roleInAuth, orgSlug, barberUser.email || 'system']
        );
      }
    }
    return memberId;
  },

  'api:deleteMember': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    const { id } = args;
    await barberPool.query(
      'DELETE FROM members WHERE id = $1 AND organization_id = $2',
      [id, barberUser.orgId]
    );
    return { success: true };
  },

  'api:updateMember': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    await checkPlanExpiry(barberUser.email);
    const { id, name, email, phone, role, photoUrl, commissionPercentage } = args;

    if (email && !isValidEmail(email)) {
      throw new Error('Informe um e-mail válido.');
    }
    
    if (role === 'barbeiro') {
      const currentMemberRes = await barberPool.query(
        "SELECT role FROM members WHERE id = $1 AND organization_id = $2",
        [id, barberUser.orgId]
      );
      if (currentMemberRes.rows.length > 0 && currentMemberRes.rows[0].role !== 'barbeiro') {
        const authRowRes = await pool.query(
          'SELECT agenda_os_plan FROM auth_users WHERE email = $1 LIMIT 1',
          [barberUser.email.toLowerCase().trim()]
        );
        const plan = authRowRes.rows[0]?.agenda_os_plan || 'AgendaOsPlan.allAccess';
        if (plan === 'AgendaOsPlan.appointmentsOnly') {
          const countRes = await barberPool.query(
            "SELECT COUNT(*) FROM members WHERE organization_id = $1 AND role = 'barbeiro'",
            [barberUser.orgId]
          );
          const count = parseInt(countRes.rows[0].count, 10);
          if (count >= 2) {
            throw new Error('Limite de barbeiros atingido. O plano básico permite no máximo 2 barbeiros.');
          }
        }
      }
    }

    if (commissionPercentage !== undefined) {
      await barberPool.query(
        `UPDATE members 
         SET name = $1, email = $2, phone = $3, role = $4, photo_url = $5, commission_percentage = $6
         WHERE id = $7 AND organization_id = $8`,
        [name, email || null, phone || null, role, photoUrl || null, commissionPercentage, id, barberUser.orgId]
      );
    } else {
      await barberPool.query(
        `UPDATE members 
         SET name = $1, email = $2, phone = $3, role = $4, photo_url = $5
         WHERE id = $6 AND organization_id = $7`,
        [name, email || null, phone || null, role, photoUrl || null, id, barberUser.orgId]
      );
    }
    return { success: true };
  },

  'api:updateProfile': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado.');
    const { name, email: newEmail, phone, username, photoUrl, primaryTrackerId } = args;
    const appFlavor = getAppFlavorFromRequest(req);
    const finalEmail = (newEmail || email).toLowerCase().trim();
    const finalName = (name || '').trim() || null;
    const finalPhone = (phone || '').trim() || null;
    const finalUsername = (username || '').trim().toLowerCase() || null;

    // 1. Atualizar auth_users (nome/telefone ficam aqui para GrillFlow e demais flavors)
    await pool.query(
      `UPDATE auth_users
       SET email = $1, username = $2, photo_url = $3, name = $4, phone = $5, updated_at = NOW()
       WHERE email = $6`,
      [finalEmail, finalUsername, photoUrl || null, finalName, finalPhone, email]
    );

    // 2. Sempre sincroniza com a tabela global de clientes (billing/tracker) quando fizer sentido
    try {
      const gtCheck = await pool.query('SELECT 1 FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
      if (gtCheck.rows.length > 0) {
        await pool.query(
          'UPDATE gt_clients SET name = $1, email = $2, phone = $3, photo_url = $4, primary_tracker_id = $5, updated_at = NOW() WHERE email = $6',
          [finalName || email.split('@')[0], finalEmail, finalPhone, photoUrl || null, primaryTrackerId || null, email]
        );
      } else {
        const authUser = await pool.query('SELECT role FROM auth_users WHERE email = $1 LIMIT 1', [finalEmail]);
        const role = authUser.rows[0]?.role || '';
        const shouldCreateGtClient =
          appFlavor === 'tracker' ||
          appFlavor === 'grillflow' ||
          role.startsWith('tracker') ||
          role.startsWith('grill');
        if (shouldCreateGtClient) {
          const tempDoc = `GT_${email.split('@')[0]}_${Math.floor(1000 + Math.random() * 9000)}`.substring(0, 20);
          await pool.query(
            `INSERT INTO gt_clients (id, name, document, email, phone, status, photo_url, primary_tracker_id, created_at, updated_at)
             VALUES (uuid_generate_v4(), $1, $2, $3, $4, 'active', $5, $6, NOW(), NOW())`,
            [finalName || email.split('@')[0], tempDoc, finalEmail, finalPhone || '', photoUrl || null, primaryTrackerId || null]
          );
        }
      }
    } catch (_) {}

    // 3. Atualizar tabelas específicas do app
    if (appFlavor === 'barberflow') {
      const barberUser = await getBarberUserFromRequest(req);
      const orgId = barberUser?.orgId || null;

      const userCheck = await barberPool.query('SELECT id FROM users WHERE email = $1 LIMIT 1', [email]);
      if (userCheck.rows.length > 0) {
        await barberPool.query(
          'UPDATE users SET name = $1, email = $2 WHERE email = $3',
          [finalName, finalEmail, email]
        );
      } else {
        await barberPool.query(
          `INSERT INTO users (id, name, email, role, organization_id, needs_password_change, created_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, $4, false, NOW())`,
          [finalName, finalEmail, barberUser?.role === 'barber_admin' ? 'Admin' : 'Employee', orgId]
        );
      }

      const memberCheck = await barberPool.query('SELECT id FROM members WHERE email = $1 LIMIT 1', [email]);
      if (memberCheck.rows.length > 0) {
        await barberPool.query(
          'UPDATE members SET name = $1, email = $2, phone = $3, photo_url = $4 WHERE email = $5',
          [finalName, finalEmail, finalPhone, photoUrl || null, email]
        );
      } else if (orgId) {
        await barberPool.query(
          `INSERT INTO members (id, organization_id, name, email, phone, username, role, photo_url, needs_password_change, created_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, false, NOW())`,
          [orgId, finalName, finalEmail, finalPhone, finalUsername, barberUser?.role === 'barber_admin' ? 'Admin' : 'Employee', photoUrl || null]
        );
      }
    }
    return { success: true };
  },

  'api:createService': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    const { name, description, priceCents, durationMinutes, categoryId, assignedBarbers, photoUrl } = args;
    const result = await barberPool.query(
      `INSERT INTO services (id, organization_id, name, description, price_cents, duration_minutes, active, category_id, assigned_barbers, photo_url, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, true, $6, $7, $8, NOW())
       RETURNING id`,
      [barberUser.orgId, name, description || null, priceCents || 0, durationMinutes || null, categoryId || null, assignedBarbers || [], photoUrl || null]
    );
    return result.rows[0].id;
  },

  'api:updateService': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    const { id, name, description, priceCents, durationMinutes, categoryId, assignedBarbers, photoUrl } = args;
    await barberPool.query(
      `UPDATE services 
       SET name = $1, description = $2, price_cents = $3, duration_minutes = $4, category_id = $5, assigned_barbers = $6, photo_url = $7
       WHERE id = $8 AND organization_id = $9`,
      [name, description || null, priceCents || 0, durationMinutes || null, categoryId || null, assignedBarbers || [], photoUrl || null, id, barberUser.orgId]
    );
    return { success: true };
  },

  'api:deleteService': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    const { id } = args;
    await barberPool.query(
      `DELETE FROM services WHERE id = $1 AND organization_id = $2`,
      [id, barberUser.orgId]
    );
    return { success: true };
  },

  'api:createCategory': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    const { name } = args;
    const result = await barberPool.query(
      `INSERT INTO categories (id, organization_id, name)
       VALUES (uuid_generate_v4(), $1, $2)
       RETURNING id`,
      [barberUser.orgId, name]
    );
    return result.rows[0].id;
  },

  'api:deleteCategory': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    const { id } = args;
    if (!id) throw new Error('O ID da categoria é obrigatório.');
    await barberPool.query(
      `DELETE FROM categories WHERE id = $1 AND organization_id = $2`,
      [id, barberUser.orgId]
    );
    return { success: true };
  },

  'api:createAppointment': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    await checkPlanExpiry(barberUser.email);
    const { customerName, service, time, barber, date } = args;
    const normalizedDate = date ? String(date).substring(0, 10) : null;
    const result = await barberPool.query(
      `INSERT INTO appointments (id, organization_id, customer_name, service, time, barber, date, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, NOW())
       RETURNING id`,
      [barberUser.orgId, customerName, service, time, barber || null, normalizedDate]
    );
    return result.rows[0].id;
  },

  'api:cancelAppointment': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    const { id } = args;
    await barberPool.query(
      `DELETE FROM appointments WHERE id = $1 AND organization_id = $2`,
      [id, barberUser.orgId]
    );
    return true;
  },

  'api:createExpense': async (req, args) => {
    const barberUser = await getBarberUserFromRequest(req);
    if (!barberUser?.orgId) throw new Error('Não autenticado ou sem organização.');
    const { title, amountCents, category, memberId, referenceMonth, observations, paymentDate } = args;
    const result = await barberPool.query(
      `INSERT INTO transactions (id, organization_id, title, type, amount_cents, date, member_id, category, reference_month, payment_date, observations, created_at)
       VALUES (uuid_generate_v4(), $1, $2, 'expense', $3, NOW(), $4, $5, $6, $7, $8, NOW())
       RETURNING id`,
      [barberUser.orgId, title, amountCents || 0, memberId || null, category || null, referenceMonth || null, paymentDate || null, observations || null]
    );
    return result.rows[0].id;
  },

  'api:createLibraryImage': async (req, args) => {
    const { url, name } = args;
    if (!url) throw new Error('A URL da imagem é obrigatória.');
    const result = await barberPool.query(
      `INSERT INTO service_library_images (id, url, name, created_at)
       VALUES (uuid_generate_v4(), $1, $2, NOW())
       RETURNING id`,
      [url, name || null]
    );
    return result.rows[0].id;
  },

  'api:deleteLibraryImage': async (req, args) => {
    const { id } = args;
    if (!id) throw new Error('O ID da imagem é obrigatório.');
    await barberPool.query(
      'DELETE FROM service_library_images WHERE id = $1',
      [id]
    );
    return { success: true };
  },

  // ─── Billing BarberFlow ────────────────────────────────────────────────────

  'barber_billing:createPayment': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) throw new Error('Não autenticado.');

    const { plan, existingInvoiceId } = args;
    if (!plan && !existingInvoiceId) throw new Error('Plano ou fatura existente é obrigatório.');

    // Resolve nome do usuário para o PIX
    let displayName = email.split('@')[0];
    try {
      const authRes = await pool.query('SELECT username FROM auth_users WHERE email = $1 LIMIT 1', [email]);
      if (authRes.rows[0]?.username) displayName = authRes.rows[0].username;
    } catch (_) {}

    const clientId = await upsertBarberGtClient(email, displayName);

    // Se há uma fatura existente, gera PIX para ela
    if (existingInvoiceId) {
      const invoiceRes = await pool.query(
        "SELECT * FROM gt_invoices WHERE id = $1 AND client_id = $2 LIMIT 1",
        [existingInvoiceId, clientId]
      );
      if (invoiceRes.rows.length === 0) throw new Error('Fatura não encontrada.');
      const invoice = invoiceRes.rows[0];
      // Retorna PIX existente se ainda válido (30 min)
      if (invoice.qr_code && invoice.qr_code_base64 && invoice.updated_at &&
          (Date.now() - new Date(invoice.updated_at).getTime() < 30 * 60 * 1000)) {
        return toConvex(invoice);
      }
      const amount = parseFloat(invoice.amount);
      const planName = amount > 50 ? 'Plano Premium' : 'Plano Básico';
      const description = `${planName} - Agenda OS / BarberFlow`;
      const paymentData = await createPixPayment(amount, description, email, displayName);
      const updateRes = await pool.query(
        `UPDATE gt_invoices SET payment_id = $1, qr_code = $2, qr_code_base64 = $3, mp_account_used = $4, updated_at = NOW()
         WHERE id = $5 RETURNING *`,
        [paymentData.paymentId, paymentData.qrCode, paymentData.qrCodeBase64, paymentData.mpAccountUsed, invoice.id]
      );
      return toConvex(updateRes.rows[0]);
    }

    // Cria nova fatura para o plano selecionado
    const amount = PLAN_AMOUNT[plan];
    if (!amount) throw new Error(`Plano inválido: ${plan}`);
    const planName = plan === 'premium' ? 'Plano Premium' : 'Plano Básico';
    const description = `${planName} - Agenda OS / BarberFlow`;

    // Verifica fatura pendente recente (evita duplicatas em 30 min)
    const existingRes = await pool.query(
      `SELECT * FROM gt_invoices WHERE client_id = $1 AND status = 'pending'
       AND notes = $2 AND created_at > NOW() - INTERVAL '30 minutes' LIMIT 1`,
      [clientId, `barberflow:${plan}`]
    );
    if (existingRes.rows.length > 0) {
      const existingInvoice = existingRes.rows[0];
      // Gera PIX se não tem ainda
      if (!existingInvoice.qr_code) {
        const paymentData = await createPixPayment(amount, description, email, displayName);
        const updateRes = await pool.query(
          `UPDATE gt_invoices SET payment_id = $1, qr_code = $2, qr_code_base64 = $3, mp_account_used = $4, updated_at = NOW()
           WHERE id = $5 RETURNING *`,
          [paymentData.paymentId, paymentData.qrCode, paymentData.qrCodeBase64, paymentData.mpAccountUsed, existingInvoice.id]
        );
        return toConvex(updateRes.rows[0]);
      }
      return toConvex(existingInvoice);
    }

    const dueDate = new Date(Date.now() + 5 * 24 * 60 * 60 * 1000);
    const paymentData = await createPixPayment(amount, description, email, displayName);
    const insertRes = await pool.query(
      `INSERT INTO gt_invoices (
        id, client_id, amount, status, payment_method, payment_id, qr_code, qr_code_base64,
        mp_account_used, invoice_type, is_first_invoice, due_date, notes, created_at, updated_at
      ) VALUES (
        uuid_generate_v4(), $1, $2, 'pending', 'pix', $3, $4, $5, $6, 'monthly', false, $7, $8, NOW(), NOW()
      ) RETURNING *`,
      [
        clientId, amount,
        paymentData.paymentId, paymentData.qrCode, paymentData.qrCodeBase64, paymentData.mpAccountUsed,
        dueDate, `barberflow:${plan}`
      ]
    );
    console.log(`[BarberBilling] Fatura PIX criada para ${email} — Plano: ${planName} — R$${amount}`);
    return toConvex(insertRes.rows[0]);
  },

  'barber_billing:activatePlan': async (req, args) => {
    // Chamado internamente ou pelo admin para ativar plano após pagamento confirmado
    const { invoiceId } = args;
    if (!invoiceId) throw new Error('invoiceId é obrigatório.');

    const invoiceRes = await pool.query(
      `SELECT i.*, c.email as client_email FROM gt_invoices i
       JOIN gt_clients c ON i.client_id = c.id
       WHERE i.id = $1 LIMIT 1`,
      [invoiceId]
    );
    if (invoiceRes.rows.length === 0) throw new Error('Fatura não encontrada.');
    const invoice = invoiceRes.rows[0];
    const notes = invoice.notes || '';
    const plan = notes.startsWith('barberflow:') ? notes.replace('barberflow:', '') : 'premium';
    const planEnum = PLAN_ENUM[plan] || 'AgendaOsPlan.allAccess';

    // Atualiza agenda_os_plan do usuário e estende a validade
    await pool.query(
      `UPDATE auth_users 
       SET agenda_os_plan = $1, 
           agenda_os_paid_until = COALESCE(
             GREATEST(agenda_os_paid_until, NOW()), 
             NOW()
           ) + INTERVAL '30 days' 
       WHERE email = $2`,
      [planEnum, invoice.client_email]
    );
    console.log(`[BarberBilling] Plano ${planEnum} ativado para ${invoice.client_email}`);
    return { success: true, plan: planEnum };
  },

  'barber:organizations:updateBranding': async (req, args) => {
    const {
      organizationId, name, slug, primaryColor, secondaryColor, logoUrl,
      appName, packageId, versionName, versionCode, loginVideoUrl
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
    if (loginVideoUrl !== undefined) {
      fields.push(`login_video_url = $${idx++}`);
      values.push(loginVideoUrl);
    }

    if (fields.length === 0) return { success: true };

    values.push(organizationId);
    const queryStr = `UPDATE organizations SET ${fields.join(', ')} WHERE id = $${idx}`;
    await barberPool.query(queryStr, values);
    return { success: true };
  }
};

