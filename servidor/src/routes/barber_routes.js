import { barberPool } from '../db_barber.js';
import { pool } from '../db.js';
import { toConvex, getBarberUserFromRequest, getUserEmailFromRequest, getAppFlavorFromRequest, isTrackerAdmin } from './convex_emu_core.js';
import { generateFirstInstallationInvoice } from '../billing_helpers.js';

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
    if (appFlavor === 'barberflow') {
      const barberUser = await getBarberUserFromRequest(req);
      if (!barberUser) {
        const authUserRes = await pool.query(
          'SELECT id, username, photo_url, agenda_os_plan, role FROM auth_users WHERE email = $1 LIMIT 1',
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
              'SELECT name, phone, photo_url FROM gt_clients WHERE email = $1 LIMIT 1',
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
              agendaOsPlan: authRow.agenda_os_plan || 'AgendaOsPlan.allAccess',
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
          'SELECT id, username, photo_url, agenda_os_plan FROM auth_users WHERE email = $1 LIMIT 1',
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
          'SELECT name, phone, photo_url FROM gt_clients WHERE email = $1 LIMIT 1',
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
          agendaOsPlan: authRow.agenda_os_plan || 'AgendaOsPlan.allAccess',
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
          organization: org ? { _id: org.id, name: org.name, slug: org.slug, isFallback: u === null } : null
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
          agendaOsPlan: authRow.agenda_os_plan || 'AgendaOsPlan.allAccess',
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
      const clientRes = await pool.query('SELECT * FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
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
            needsPasswordChange: false
          },
          organization: {
            _id: "client_org_id",
            name: client.name,
            slug: client.id
          }
        };
      } else {
        const authUserRes = await pool.query('SELECT username, agenda_os_plan FROM auth_users WHERE email = $1 LIMIT 1', [email]);
        const agendaOsPlan = authUserRes.rows.length > 0 ? authUserRes.rows[0].agenda_os_plan : 'AgendaOsPlan.allAccess';
        return {
          user: {
            _id: "fallback_client_id",
            name: "Client",
            email: email,
            role: "Client",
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
      'UPDATE auth_users SET agenda_os_plan = $1 WHERE email = $2',
      [plan, email.toLowerCase().trim()]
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
      const { name, slug } = args;
      let orgSlug = slug || name.toLowerCase().replace(/\s+/g, '-').replace(/[^a-z0-9-]/g, '');
      
      // Previne conflitos de slug gerando um sufixo aleatório se já existir no banco
      const slugCheck = await barberPool.query('SELECT id FROM organizations WHERE slug = $1 LIMIT 1', [orgSlug]);
      if (slugCheck.rows.length > 0) {
        orgSlug = `${orgSlug}-${Math.floor(1000 + Math.random() * 9000)}`;
      }
      
      const orgResult = await barberPool.query(
        `INSERT INTO organizations (id, name, slug, ecosystem, created_at)
         VALUES (uuid_generate_v4(), $1, $2, 'barber_flow', NOW())
         ON CONFLICT (slug) DO UPDATE SET name = $1
         RETURNING id`,
        [name, orgSlug]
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
        const result = await pool.query(
          `INSERT INTO gt_clients (id, name, document, email, phone, status, notes, created_at, updated_at)
           VALUES (uuid_generate_v4(), $1, '', $2, '', 'active', '', NOW(), NOW())
           RETURNING id`,
          [args.name, email]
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
    const { name, email, phone, role, username, photoUrl, commissionPercentage } = args;
    const commission = commissionPercentage !== undefined ? commissionPercentage : 50;
    
    const result = await barberPool.query(
      `INSERT INTO members (id, organization_id, name, email, phone, role, username, photo_url, commission_percentage, needs_password_change, created_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, true, NOW())
       RETURNING id`,
      [barberUser.orgId, name, email || null, phone || null, role || 'barbeiro', username || null, photoUrl || null, commission]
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
    const { id, name, email, phone, role, photoUrl, commissionPercentage } = args;
    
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
    const { name, email: newEmail, phone, username, photoUrl } = args;
    const appFlavor = getAppFlavorFromRequest(req);

    // 1. Atualizar auth_users
    await pool.query(
      'UPDATE auth_users SET email = $1, username = $2, photo_url = $3, updated_at = NOW() WHERE email = $4',
      [newEmail || email, username || null, photoUrl || null, email]
    );

    // 2. Sempre sincroniza com a tabela global de clientes do Tracker (gt_clients) se o email existir lá
    try {
      const gtCheck = await pool.query('SELECT 1 FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
      if (gtCheck.rows.length > 0) {
        await pool.query(
          'UPDATE gt_clients SET name = $1, email = $2, phone = $3, photo_url = $4, updated_at = NOW() WHERE email = $5',
          [name, newEmail || email, phone || null, photoUrl || null, email]
        );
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
          [name, newEmail || email, email]
        );
      } else {
        await barberPool.query(
          `INSERT INTO users (id, name, email, role, organization_id, needs_password_change, created_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, $4, false, NOW())`,
          [name, newEmail || email, barberUser?.role === 'barber_admin' ? 'Admin' : 'Employee', orgId]
        );
      }

      const memberCheck = await barberPool.query('SELECT id FROM members WHERE email = $1 LIMIT 1', [email]);
      if (memberCheck.rows.length > 0) {
        await barberPool.query(
          'UPDATE members SET name = $1, email = $2, phone = $3, photo_url = $4 WHERE email = $5',
          [name, newEmail || email, phone || null, photoUrl || null, email]
        );
      } else if (orgId) {
        await barberPool.query(
          `INSERT INTO members (id, organization_id, name, email, phone, username, role, photo_url, needs_password_change, created_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, false, NOW())`,
          [orgId, name, newEmail || email, phone || null, username || null, barberUser?.role === 'barber_admin' ? 'Admin' : 'Employee', photoUrl || null]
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
  }
};

