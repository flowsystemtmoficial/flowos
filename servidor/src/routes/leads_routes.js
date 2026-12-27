import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest } from './convex_emu_core.js';

const LEAD_STATUSES = ['novo', 'contatado', 'interessado', 'demo', 'cliente', 'perdido', 'numero_invalido'];

const PLACES_FIELD_MASK = [
  'places.id',
  'places.displayName',
  'places.formattedAddress',
  'places.nationalPhoneNumber',
  'places.websiteUri',
  'places.rating',
  'places.userRatingCount',
  'places.googleMapsUri',
  'places.location',
  'nextPageToken',
].join(',');

async function getGoogleMapsKey() {
  // Chave só do servidor: a de ecosystem_configs é entregue aos apps.
  if (process.env.GOOGLE_PLACES_API_KEY) return process.env.GOOGLE_PLACES_API_KEY;
  try {
    const result = await pool.query(
      `SELECT google_maps_key FROM ecosystem_configs
       WHERE google_maps_key IS NOT NULL AND google_maps_key != ''
       LIMIT 1`
    );
    if (result.rows.length > 0 && result.rows[0].google_maps_key) {
      return result.rows[0].google_maps_key;
    }
  } catch (_) {
    // sem tabela ou sem banco: cai no erro abaixo
  }
  throw new Error('Busca no Google Maps sem chave configurada (GOOGLE_PLACES_API_KEY).');
}

function normalizeWhatsApp(phone) {
  if (!phone) return null;
  const digits = phone.replace(/\D/g, '');
  if (!digits) return null;
  if (digits.startsWith('55') && digits.length >= 12) return digits;
  if (digits.length >= 10 && digits.length <= 11) return `55${digits}`;
  return digits;
}

function extractInstagramHandle(url) {
  if (!url) return null;
  try {
    const match = url.match(/instagram\.com\/([a-zA-Z0-9._]+)/i);
    if (match && match[1]) {
      const handle = match[1].replace(/\/$/, '');
      if (!['p', 'reel', 'stories', 'explore', 'direct', 'accounts', 'login'].includes(handle.toLowerCase())) {
        return `@${handle}`;
      }
    }
  } catch (_) {}
  return null;
}

function mapPlaceToLead(place, { niche, city, productId }) {
  const placeId = place.id?.replace(/^places\//, '') || null;
  const phone = place.nationalPhoneNumber || null;
  const lat = place.location?.latitude ?? null;
  const lng = place.location?.longitude ?? null;
  const website = place.websiteUri || null;
  const instagram = extractInstagramHandle(website);

  return {
    name: place.displayName?.text || 'Sem nome',
    phone,
    whatsapp: normalizeWhatsApp(phone),
    address: place.formattedAddress || null,
    city: city || null,
    website,
    instagram,
    googlePlaceId: placeId,
    googleRating: place.rating ?? null,
    googleRatingCount: place.userRatingCount ?? null,
    googleMapsUrl: place.googleMapsUri || null,
    latitude: lat,
    longitude: lng,
    niche: niche || null,
    productId: productId || 'barberflow',
    status: 'novo',
    source: 'google_maps',
  };
}

async function searchPlacesText(query, pageToken = null) {
  const apiKey = await getGoogleMapsKey();
  const body = { textQuery: query, languageCode: 'pt-BR' };
  if (pageToken) body.pageToken = pageToken;

  const response = await fetch('https://places.googleapis.com/v1/places:searchText', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': apiKey,
      'X-Goog-FieldMask': PLACES_FIELD_MASK,
    },
    body: JSON.stringify(body),
  });

  if (!response.ok) {
    const errText = await response.text();
    throw new Error(`Google Places API error (${response.status}): ${errText}`);
  }

  return response.json();
}

function buildListQuery(args) {
  const conditions = [];
  const params = [];
  let idx = 1;

  if (args.status) {
    conditions.push(`status = $${idx++}`);
    params.push(args.status);
  }
  if (args.productId) {
    conditions.push(`product_id = $${idx++}`);
    params.push(args.productId);
  }
  if (args.city) {
    conditions.push(`LOWER(city) = LOWER($${idx++})`);
    params.push(args.city);
  }
  if (args.search) {
    conditions.push(`(
      LOWER(name) LIKE LOWER($${idx}) OR
      LOWER(address) LIKE LOWER($${idx}) OR
      LOWER(phone) LIKE LOWER($${idx}) OR
      LOWER(niche) LIKE LOWER($${idx})
    )`);
    params.push(`%${args.search}%`);
    idx++;
  }

  const where = conditions.length ? `WHERE ${conditions.join(' AND ')}` : '';
  return { where, params };
}

export const leadsQueries = {
  'gt_leads:searchPlaces': async (req, args) => {
    const niche = (args.niche || '').trim();
    const city = (args.city || '').trim();
    const productId = args.productId || 'barberflow';
    const requireNoWebsite = args.requireNoWebsite === true;
    const requireWhatsapp = args.requireWhatsapp === true;
    const sortBy = args.sortBy || null;
    const parsedLimit = parseInt(args.limit, 10);
    const limit = Number.isFinite(parsedLimit) ? Math.max(1, Math.min(200, parsedLimit)) : null;

    let query = (args.query || '').trim();
    if (!query) {
      if (niche && city && !niche.toLowerCase().includes(city.toLowerCase())) {
        query = `${niche} em ${city}`;
      } else if (niche) {
        query = niche;
      } else if (city) {
        query = city;
      }
    }

    if (!query) {
      throw new Error('Informe o termo ou nicho e cidade para buscar.');
    }
    const allPlaces = [];
    let pageToken = null;
    let pages = 0;

    do {
      const data = await searchPlacesText(query, pageToken);
      const places = data.places || [];
      allPlaces.push(...places.map((p) => mapPlaceToLead(p, { niche, city, productId })));
      pageToken = data.nextPageToken || null;
      pages++;
      if (pageToken) {
        await new Promise((r) => setTimeout(r, 2000));
      }
    } while (pageToken && pages < 10);

    const placeIds = allPlaces.map((p) => p.googlePlaceId).filter(Boolean);
    let existingIds = new Set();
    if (placeIds.length > 0) {
      const existing = await pool.query(
        'SELECT google_place_id FROM gt_leads WHERE google_place_id = ANY($1)',
        [placeIds]
      );
      existingIds = new Set(existing.rows.map((r) => r.google_place_id));
    }

    let results = allPlaces.map((lead) => ({
      ...lead,
      alreadyImported: lead.googlePlaceId ? existingIds.has(lead.googlePlaceId) : false,
    }));

    if (requireNoWebsite) {
      results = results.filter((lead) => !lead.website);
    }
    if (requireWhatsapp) {
      results = results.filter((lead) => !!lead.whatsapp);
    }
    if (sortBy === 'rating') {
      results.sort((a, b) => (b.googleRating ?? -1) - (a.googleRating ?? -1));
    }
    if (limit) {
      results = results.slice(0, limit);
    }

    return results;
  },

  'gt_leads:list': async (req, args) => {
    const { where, params } = buildListQuery(args || {});
    const result = await pool.query(
      `SELECT * FROM gt_leads ${where} ORDER BY created_at DESC LIMIT 500`,
      params
    );
    return result.rows.map((row) => toConvex(row));
  },

  'gt_leads:get': async (req, args) => {
    if (!args.id) throw new Error('ID do lead é obrigatório.');
    const result = await pool.query('SELECT * FROM gt_leads WHERE id = $1 LIMIT 1', [args.id]);
    return toConvex(result.rows[0] || null);
  },

  'gt_leads:metrics': async (req, args) => {
    const productId = args?.productId ? String(args.productId) : null;
    const result = await pool.query(
      `SELECT status, COUNT(*)::int AS count
       FROM gt_leads
       WHERE ($1::text IS NULL OR product_id = $1)
       GROUP BY status`,
      [productId]
    );
    const metrics = { total: 0 };
    for (const status of LEAD_STATUSES) metrics[status] = 0;
    for (const row of result.rows) {
      metrics[row.status] = row.count;
      metrics.total += row.count;
    }
    return metrics;
  },

  'gt_leads:random': async (req, args) => {
    const excludeStatuses = args.excludeStatuses || ['cliente', 'perdido'];
    const result = await pool.query(
      `SELECT * FROM gt_leads
       WHERE status != ALL($1::varchar[])
         AND ($2::text IS NULL OR product_id = $2)
       ORDER BY RANDOM()
       LIMIT 1`,
      [excludeStatuses, args.productId ? String(args.productId) : null]
    );
    if (result.rows.length === 0) {
      throw new Error('Nenhum lead disponível para sorteio.');
    }
    return toConvex(result.rows[0]);
  },
};

export const leadsMutations = {
  'gt_leads:importBatch': async (req, args) => {
    const leads = args.leads || [];
    const createdBy = (await getUserEmailFromRequest(req)) || args.createdBy || null;
    let imported = 0;
    let skipped = 0;
    const saved = [];

    for (const lead of leads) {
      if (!lead.name) {
        skipped++;
        continue;
      }

      if (lead.googlePlaceId) {
        const dup = await pool.query(
          'SELECT * FROM gt_leads WHERE google_place_id = $1 LIMIT 1',
          [lead.googlePlaceId]
        );
        if (dup.rows.length > 0) {
          skipped++;
          saved.push(toConvex(dup.rows[0]));
          continue;
        }
      }

      const inserted = await pool.query(
        `INSERT INTO gt_leads (
          name, phone, whatsapp, email, address, city, website,
          google_place_id, google_rating, google_maps_url,
          latitude, longitude, niche, product_id, status, source,
          notes, owner_name, created_by, created_at, updated_at
        ) VALUES (
          $1, $2, $3, $4, $5, $6, $7,
          $8, $9, $10,
          $11, $12, $13, $14, $15, $16,
          $17, $18, $19, NOW(), NOW()
        ) RETURNING *`,
        [
          lead.name,
          lead.phone || null,
          lead.whatsapp || normalizeWhatsApp(lead.phone),
          lead.email || null,
          lead.address || null,
          lead.city || null,
          lead.website || null,
          lead.googlePlaceId || null,
          lead.googleRating ?? null,
          lead.googleMapsUrl || null,
          lead.latitude ?? null,
          lead.longitude ?? null,
          lead.niche || null,
          lead.productId || 'barberflow',
          'novo',
          lead.source || 'google_maps',
          lead.notes || null,
          lead.ownerName || null,
          createdBy,
        ]
      );
      imported++;
      saved.push(toConvex(inserted.rows[0]));
    }

    return { imported, skipped, leads: saved };
  },

  'gt_leads:markContacted': async (req, args) => {
    let row = null;
    if (args.id) {
      const found = await pool.query('SELECT * FROM gt_leads WHERE id = $1 LIMIT 1', [args.id]);
      row = found.rows[0] || null;
    }
    if (!row && args.googlePlaceId) {
      const found = await pool.query(
        'SELECT * FROM gt_leads WHERE google_place_id = $1 LIMIT 1',
        [args.googlePlaceId]
      );
      row = found.rows[0] || null;
    }
    if (!row) {
      const wa = normalizeWhatsApp(args.whatsapp || args.phone);
      if (wa) {
        const found = await pool.query(
          `SELECT * FROM gt_leads
           WHERE whatsapp = $1 OR phone = $2
           ORDER BY updated_at DESC
           LIMIT 1`,
          [wa, args.phone || null]
        );
        row = found.rows[0] || null;
      }
    }
    if (!row) return { updated: false };

    const keep = new Set(['interessado', 'demo', 'cliente', 'perdido']);
    if (keep.has(row.status)) {
      return { updated: false, _id: row.id, status: row.status };
    }

    await pool.query(
      `UPDATE gt_leads SET status = 'contatado', updated_at = NOW() WHERE id = $1`,
      [row.id]
    );
    return { updated: true, _id: row.id, status: 'contatado' };
  },

  'gt_leads:create': async (req, args) => {
    const createdBy = (await getUserEmailFromRequest(req)) || args.createdBy || null;
    const status = LEAD_STATUSES.includes(args.status) ? args.status : 'novo';

    const result = await pool.query(
      `INSERT INTO gt_leads (
        name, phone, whatsapp, email, address, city, website,
        niche, product_id, status, source, notes, owner_name, created_by,
        created_at, updated_at
      ) VALUES (
        $1, $2, $3, $4, $5, $6, $7,
        $8, $9, $10, $11, $12, $13, $14,
        NOW(), NOW()
      ) RETURNING id`,
      [
        args.name,
        args.phone || null,
        args.whatsapp || normalizeWhatsApp(args.phone),
        args.email || null,
        args.address || null,
        args.city || null,
        args.website || null,
        args.niche || null,
        args.productId || 'barberflow',
        status,
        args.source || 'manual',
        args.notes || null,
        args.ownerName || null,
        createdBy,
      ]
    );
    return result.rows[0].id;
  },

  'gt_leads:update': async (req, args) => {
    let leadId = args.id;
    if (!leadId && args.googlePlaceId) {
      const found = await pool.query(
        'SELECT id FROM gt_leads WHERE google_place_id = $1 LIMIT 1',
        [args.googlePlaceId]
      );
      leadId = found.rows[0]?.id;
    }
    if (!leadId) throw new Error('ID do lead é obrigatório.');

    const fields = [];
    const params = [];
    let idx = 1;

    const setField = (col, val) => {
      fields.push(`${col} = $${idx++}`);
      params.push(val);
    };

    if (args.name !== undefined) setField('name', args.name);
    if (args.phone !== undefined) setField('phone', args.phone);
    if (args.whatsapp !== undefined) setField('whatsapp', args.whatsapp);
    if (args.email !== undefined) setField('email', args.email);
    if (args.address !== undefined) setField('address', args.address);
    if (args.city !== undefined) setField('city', args.city);
    if (args.website !== undefined) setField('website', args.website);
    if (args.niche !== undefined) setField('niche', args.niche);
    if (args.productId !== undefined) setField('product_id', args.productId);
    if (args.notes !== undefined) setField('notes', args.notes);
    if (args.ownerName !== undefined) setField('owner_name', args.ownerName);
    if (args.nextActionDate !== undefined) {
      setField('next_action_date', args.nextActionDate ? new Date(args.nextActionDate) : null);
    }
    if (args.status !== undefined) {
      if (!LEAD_STATUSES.includes(args.status)) {
        throw new Error(`Status inválido: ${args.status}`);
      }
      setField('status', args.status);
    }

    if (fields.length === 0) return true;

    fields.push('updated_at = NOW()');
    params.push(leadId);

    await pool.query(
      `UPDATE gt_leads SET ${fields.join(', ')} WHERE id = $${idx}`,
      params
    );
    return true;
  },

  'gt_leads:remove': async (req, args) => {
    if (!args.id) throw new Error('ID do lead é obrigatório.');
    await pool.query('DELETE FROM gt_leads WHERE id = $1', [args.id]);
    return true;
  },
};
