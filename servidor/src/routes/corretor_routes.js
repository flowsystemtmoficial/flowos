import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest } from './convex_emu_core.js';

let _schemaReady = false;
async function ensureCorretorSchema() {
  if (_schemaReady) return;
  try {
    await pool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');
    await pool.query(`
      CREATE TABLE IF NOT EXISTS cl_agencies (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        name VARCHAR(255) NOT NULL,
        slug VARCHAR(120) UNIQUE NOT NULL,
        owner_name VARCHAR(255),
        email VARCHAR(255),
        phone VARCHAR(40),
        whatsapp VARCHAR(40),
        creci VARCHAR(60),
        creci_state VARCHAR(10),
        city VARCHAR(120),
        primary_color VARCHAR(16) DEFAULT '#10B981',
        status VARCHAR(20) DEFAULT 'active',
        created_at TIMESTAMPTZ DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS cl_properties (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID REFERENCES cl_agencies(id) ON DELETE SET NULL,
        title VARCHAR(255) NOT NULL,
        slug VARCHAR(160) NOT NULL,
        purpose VARCHAR(20) DEFAULT 'sale',
        property_type VARCHAR(30) DEFAULT 'apartment',
        status VARCHAR(20) DEFAULT 'available',
        price NUMERIC(14,2) DEFAULT 0,
        condo_fee NUMERIC(12,2) DEFAULT 0,
        iptu NUMERIC(12,2) DEFAULT 0,
        area_m2 NUMERIC(10,2) DEFAULT 0,
        bedrooms INTEGER DEFAULT 0,
        bathrooms INTEGER DEFAULT 0,
        parking_spots INTEGER DEFAULT 0,
        neighborhood VARCHAR(160),
        city VARCHAR(120),
        state VARCHAR(10),
        address VARCHAR(255),
        description TEXT,
        photo_urls JSONB DEFAULT '[]'::jsonb,
        featured BOOLEAN DEFAULT FALSE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cl_properties_status ON cl_properties(status);

      CREATE TABLE IF NOT EXISTS cl_property_leads (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID REFERENCES cl_agencies(id) ON DELETE SET NULL,
        property_id UUID REFERENCES cl_properties(id) ON DELETE SET NULL,
        name VARCHAR(255) NOT NULL,
        email VARCHAR(255),
        phone VARCHAR(40),
        message TEXT,
        source VARCHAR(30) DEFAULT 'manual',
        status VARCHAR(30) DEFAULT 'new',
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cl_leads_status ON cl_property_leads(status);

      CREATE TABLE IF NOT EXISTS cl_visits (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID REFERENCES cl_agencies(id) ON DELETE SET NULL,
        property_id UUID REFERENCES cl_properties(id) ON DELETE SET NULL,
        lead_name VARCHAR(255) NOT NULL,
        lead_phone VARCHAR(40),
        broker_name VARCHAR(255),
        scheduled_at TIMESTAMPTZ NOT NULL,
        status VARCHAR(30) DEFAULT 'scheduled',
        notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_cl_visits_sched ON cl_visits(scheduled_at);
    `);
    _schemaReady = true;
  } catch (err) {
    console.error('[CorretorLink] Erro ao inicializar schema PostgreSQL:', err.message);
  }
}

ensureCorretorSchema();

function slugify(text) {
  return String(text || 'imovel')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-|-$/g, '')
    .slice(0, 80) || 'imovel';
}

async function requireAuth(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email) {
    const err = new Error('Não autenticado.');
    err.statusCode = 401;
    throw err;
  }
  return email;
}

export const corretorQueries = {
  'corretor:dashboard': async (req) => {
    await requireAuth(req);
    await ensureCorretorSchema();

    const [propsRes, leadsRes, visitsRes, agenciesRes] = await Promise.all([
      pool.query('SELECT status, price, purpose FROM cl_properties'),
      pool.query('SELECT status FROM cl_property_leads'),
      pool.query('SELECT status FROM cl_visits'),
      pool.query('SELECT COUNT(*)::int AS total FROM cl_agencies'),
    ]);

    const props = propsRes.rows;
    const available = props.filter((p) => p.status === 'available');
    const vgv = available
      .filter((p) => p.purpose === 'sale')
      .reduce((s, p) => s + Number(p.price || 0), 0);
    const rentalMonthly = available
      .filter((p) => p.purpose === 'rent')
      .reduce((s, p) => s + Number(p.price || 0), 0);

    const leads = leadsRes.rows;
    const newLeads = leads.filter((l) => l.status === 'new').length;

    const visits = visitsRes.rows;
    const scheduledVisits = visits.filter((v) => v.status === 'scheduled').length;

    return {
      totalProperties: props.length,
      availableProperties: available.length,
      soldOrRented: props.filter((p) => p.status === 'sold' || p.status === 'rented').length,
      vgvAvailable: vgv,
      rentalMonthlyAvailable: rentalMonthly,
      totalLeads: leads.length,
      newLeads,
      scheduledVisits,
      totalAgencies: agenciesRes.rows[0]?.total || 0,
    };
  },

  'corretor:listAgencies': async (req) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    const res = await pool.query('SELECT * FROM cl_agencies ORDER BY created_at DESC');
    return res.rows.map(toConvex);
  },

  'corretor:listProperties': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    const { status, purpose, search } = args || {};
    const clauses = [];
    const params = [];
    let i = 1;
    if (status && status !== 'all') {
      clauses.push(`status = $${i++}`);
      params.push(status);
    }
    if (purpose && purpose !== 'all') {
      clauses.push(`purpose = $${i++}`);
      params.push(purpose);
    }
    if (search && String(search).trim()) {
      clauses.push(`(title ILIKE $${i} OR neighborhood ILIKE $${i} OR city ILIKE $${i})`);
      params.push(`%${String(search).trim()}%`);
      i++;
    }
    const where = clauses.length ? `WHERE ${clauses.join(' AND ')}` : '';
    const res = await pool.query(
      `SELECT * FROM cl_properties ${where} ORDER BY featured DESC, created_at DESC`,
      params
    );
    return res.rows.map(toConvex);
  },

  'corretor:listLeads': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    const { status } = args || {};
    const params = [];
    const where = status && status !== 'all' ? 'WHERE l.status = $1' : '';
    if (where) params.push(status);

    const res = await pool.query(
      `SELECT l.*, p.title AS property_title, p.price AS property_price
       FROM cl_property_leads l
       LEFT JOIN cl_properties p ON p.id = l.property_id
       ${where}
       ORDER BY l.created_at DESC`,
      params
    );
    return res.rows.map(toConvex);
  },

  'corretor:listVisits': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    const { status } = args || {};
    const params = [];
    const where = status && status !== 'all' ? 'WHERE v.status = $1' : '';
    if (where) params.push(status);

    const res = await pool.query(
      `SELECT v.*, p.title AS property_title, p.neighborhood AS property_neighborhood
       FROM cl_visits v
       LEFT JOIN cl_properties p ON p.id = v.property_id
       ${where}
       ORDER BY v.scheduled_at ASC`,
      params
    );
    return res.rows.map(toConvex);
  },
};

export const corretorMutations = {
  'corretor:createAgency': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    const name = String(args?.name || '').trim();
    if (!name) throw new Error('Nome da imobiliária/corretor é obrigatório.');
    const slug = `${slugify(name)}-${Math.floor(100 + Math.random() * 900)}`;
    const res = await pool.query(
      `INSERT INTO cl_agencies (name, slug, owner_name, email, phone, whatsapp, creci, creci_state, city)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
       RETURNING *`,
      [
        name,
        slug,
        args.ownerName || null,
        args.email || null,
        args.phone || null,
        args.whatsapp || args.phone || null,
        args.creci || null,
        args.creciState || null,
        args.city || null,
      ]
    );
    return toConvex(res.rows[0]);
  },

  'corretor:createProperty': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    const title = String(args?.title || '').trim();
    if (!title) throw new Error('Título do imóvel é obrigatório.');
    const slug = `${slugify(title)}-${Date.now().toString(36)}`;
    const res = await pool.query(
      `INSERT INTO cl_properties (
         agency_id, title, slug, purpose, property_type, status, price,
         area_m2, bedrooms, bathrooms, parking_spots, neighborhood, city, state,
         address, description, photo_urls, featured
       ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18)
       RETURNING *`,
      [
        args.agencyId || null,
        title,
        slug,
        args.purpose || 'sale',
        args.propertyType || 'apartment',
        args.status || 'available',
        Number(args.price || 0),
        Number(args.areaM2 || 0),
        Number(args.bedrooms || 0),
        Number(args.bathrooms || 0),
        Number(args.parkingSpots || 0),
        args.neighborhood || null,
        args.city || null,
        args.state || null,
        args.address || null,
        args.description || null,
        JSON.stringify(Array.isArray(args.photoUrls) ? args.photoUrls : []),
        Boolean(args.featured),
      ]
    );
    return toConvex(res.rows[0]);
  },

  'corretor:updateProperty': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    if (!args?.id) throw new Error('id é obrigatório.');
    const res = await pool.query(
      `UPDATE cl_properties
       SET title = COALESCE($2, title),
           purpose = COALESCE($3, purpose),
           property_type = COALESCE($4, property_type),
           status = COALESCE($5, status),
           price = COALESCE($6, price),
           neighborhood = COALESCE($7, neighborhood),
           city = COALESCE($8, city),
           bedrooms = COALESCE($9, bedrooms),
           bathrooms = COALESCE($10, bathrooms),
           parking_spots = COALESCE($11, parking_spots),
           area_m2 = COALESCE($12, area_m2),
           description = COALESCE($13, description),
           featured = COALESCE($14, featured),
           updated_at = NOW()
       WHERE id = $1
       RETURNING *`,
      [
        args.id,
        args.title || null,
        args.purpose || null,
        args.propertyType || null,
        args.status || null,
        args.price !== undefined ? Number(args.price) : null,
        args.neighborhood ?? null,
        args.city ?? null,
        args.bedrooms !== undefined ? Number(args.bedrooms) : null,
        args.bathrooms !== undefined ? Number(args.bathrooms) : null,
        args.parkingSpots !== undefined ? Number(args.parkingSpots) : null,
        args.areaM2 !== undefined ? Number(args.areaM2) : null,
        args.description ?? null,
        args.featured !== undefined ? Boolean(args.featured) : null,
      ]
    );
    return toConvex(res.rows[0]);
  },

  'corretor:deleteProperty': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    await pool.query('DELETE FROM cl_properties WHERE id = $1', [args.id]);
    return true;
  },

  'corretor:createLead': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    const name = String(args?.name || '').trim();
    if (!name) throw new Error('Nome do lead é obrigatório.');
    const res = await pool.query(
      `INSERT INTO cl_property_leads (agency_id, property_id, name, email, phone, message, source, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING *`,
      [
        args.agencyId || null,
        args.propertyId || null,
        name,
        args.email || null,
        args.phone || null,
        args.message || null,
        args.source || 'manual',
        args.status || 'new',
      ]
    );
    return toConvex(res.rows[0]);
  },

  'corretor:updateLeadStatus': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    const res = await pool.query(
      `UPDATE cl_property_leads SET status = $2, updated_at = NOW() WHERE id = $1 RETURNING *`,
      [args.id, args.status]
    );
    return toConvex(res.rows[0]);
  },

  'corretor:deleteLead': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    await pool.query('DELETE FROM cl_property_leads WHERE id = $1', [args.id]);
    return true;
  },

  'corretor:createVisit': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    const leadName = String(args?.leadName || '').trim();
    if (!leadName) throw new Error('Nome do cliente é obrigatório.');
    const scheduledAt = args.scheduledAt ? new Date(args.scheduledAt) : new Date(Date.now() + 86400000);
    const res = await pool.query(
      `INSERT INTO cl_visits (agency_id, property_id, lead_name, lead_phone, broker_name, scheduled_at, status, notes)
       VALUES ($1, $2, $3, $4, $5, $6, 'scheduled', $7)
       RETURNING *`,
      [
        args.agencyId || null,
        args.propertyId || null,
        leadName,
        args.leadPhone || null,
        args.brokerName || null,
        scheduledAt,
        args.notes || null,
      ]
    );
    return toConvex(res.rows[0]);
  },

  'corretor:updateVisitStatus': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    const res = await pool.query(
      `UPDATE cl_visits SET status = $2 WHERE id = $1 RETURNING *`,
      [args.id, args.status]
    );
    return toConvex(res.rows[0]);
  },

  'corretor:deleteVisit': async (req, args) => {
    await requireAuth(req);
    await ensureCorretorSchema();
    await pool.query('DELETE FROM cl_visits WHERE id = $1', [args.id]);
    return true;
  },
};
