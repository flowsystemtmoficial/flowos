import { businessId, businessError } from './catalog.js';
import { mapRevision } from './company-validation.js';

export const calculateLeadSimulation = (contacts, conversion, ticket, sim = {}) => {
  const c = Math.max(0, parseInt(contacts, 10) || 0);
  const conv = Math.max(0, parseFloat(conversion) || 0);
  const t = Math.max(0, parseFloat(ticket) || 0);

  const currentClients = Math.round((c * (conv / 100)) * 100) / 100;
  const currentRevenue = Math.round((currentClients * t) * 100) / 100;

  // Parâmetros simulados
  const simContactsBoostPct = parseFloat(sim.contacts_boost_pct ?? 30) || 0;
  const simConversionRate = parseFloat(sim.projected_conversion_rate ?? Math.min(100, conv > 0 ? conv * 1.5 : 15)) || 0;
  const infraSharePct = parseFloat(sim.infra_share_pct ?? 20) || 20; // 20% do ganho adicional

  const projectedContacts = Math.round(c * (1 + (simContactsBoostPct / 100)));
  const projectedClients = Math.round((projectedContacts * (simConversionRate / 100)) * 100) / 100;
  const projectedRevenue = Math.round((projectedClients * t) * 100) / 100;

  const grossGain = Math.max(0, Math.round((projectedRevenue - currentRevenue) * 100) / 100);
  const suggestedMonthlyInfra = Math.round((grossGain * (infraSharePct / 100)) * 100) / 100;
  const suggestedSetup = Math.round(Math.max(1500, suggestedMonthlyInfra * 1.2));

  return {
    monthly_contacts: c,
    conversion_rate: conv,
    average_ticket: t,
    current_clients: currentClients,
    current_revenue: currentRevenue,
    contacts_boost_pct: simContactsBoostPct,
    projected_contacts: projectedContacts,
    projected_conversion_rate: simConversionRate,
    projected_clients: projectedClients,
    projected_revenue: projectedRevenue,
    gross_gain: grossGain,
    infra_share_pct: infraSharePct,
    suggested_monthly_infra: suggestedMonthlyInfra,
    suggested_setup: suggestedSetup,
    roi_multiple: suggestedMonthlyInfra > 0 ? Math.round((grossGain / suggestedMonthlyInfra) * 10) / 10 : 0,
    ...sim,
  };
};

export const createLeadService = pool => {
  const list = async (owner, args = {}) => {
    let query = `
      SELECT l.*, 
             m.name AS market_name,
             i.name AS infrastructure_name,
             o.name AS offer_name
      FROM aln_business_leads l 
      LEFT JOIN aln_business_markets m ON m.id = l.market_id AND m.owner_email = l.owner_email 
      LEFT JOIN aln_business_infrastructures i ON i.id = l.infrastructure_id AND i.owner_email = l.owner_email 
      LEFT JOIN aln_business_offers o ON o.id = l.offer_id AND o.owner_email = l.owner_email 
      WHERE l.owner_email = $1
    `;
    const params = [owner];
    if (args.status) {
      params.push(args.status);
      query += ` AND l.status = $${params.length}`;
    }
    if (args.market_id) {
      params.push(businessId(args.market_id));
      query += ` AND l.market_id = $${params.length}`;
    }
    query += ` ORDER BY l.updated_at DESC`;

    const rows = (await pool.query(query, params)).rows;

    const summary = {
      total: rows.length,
      novo: rows.filter(r => r.status === 'novo').length,
      diagnostico: rows.filter(r => r.status === 'diagnostico').length,
      proposta: rows.filter(r => r.status === 'proposta').length,
      ganho: rows.filter(r => r.status === 'ganho').length,
      perdido: rows.filter(r => r.status === 'perdido').length,
      total_potential_gain: rows.reduce((acc, r) => acc + (parseFloat(r.simulation?.gross_gain) || 0), 0),
      total_suggested_infra: rows.reduce((acc, r) => acc + (parseFloat(r.simulation?.suggested_monthly_infra) || 0), 0),
    };

    return { leads: rows, summary };
  };

  const get = async (owner, args) => {
    const id = businessId(args.id);
    const row = (await pool.query(`
      SELECT l.*, 
             m.name AS market_name,
             i.name AS infrastructure_name,
             o.name AS offer_name
      FROM aln_business_leads l 
      LEFT JOIN aln_business_markets m ON m.id = l.market_id AND m.owner_email = l.owner_email 
      LEFT JOIN aln_business_infrastructures i ON i.id = l.infrastructure_id AND i.owner_email = l.owner_email 
      LEFT JOIN aln_business_offers o ON o.id = l.offer_id AND o.owner_email = l.owner_email 
      WHERE l.id = $1 AND l.owner_email = $2
    `, [id, owner])).rows[0];

    if (!row) throw businessError('Lead não encontrado nesta conta.', 404);
    return row;
  };

  const save = async (owner, args) => {
    const name = String(args.name || '').trim();
    if (!name) throw businessError('Informe o nome da empresa ou lead.');

    const contactName = String(args.contact_name || '').trim();
    const contactPhone = String(args.contact_phone || '').trim();
    const contactEmail = String(args.contact_email || '').trim();
    const marketId = args.market_id ? businessId(args.market_id) : null;
    const niche = String(args.niche || '').trim();
    const infrastructureId = args.infrastructure_id ? businessId(args.infrastructure_id) : null;
    const offerId = args.offer_id ? businessId(args.offer_id) : null;
    const indicatedPlan = String(args.indicated_plan || '').trim();
    const nextStep = String(args.next_step || '').trim();
    const nextStepDate = args.next_step_date ? String(args.next_step_date).trim().slice(0, 10) : null;

    const status = ['novo', 'diagnostico', 'proposta', 'ganho', 'perdido'].includes(args.status) ? args.status : 'novo';
    const notes = String(args.notes || '').trim();

    const monthlyContacts = Math.max(0, parseInt(args.monthly_contacts, 10) || 0);
    const conversionRate = Math.max(0, parseFloat(args.conversion_rate) || 0);
    const averageTicket = Math.max(0, parseFloat(args.average_ticket) || 0);

    const diagnosis = args.diagnosis && typeof args.diagnosis === 'object' ? args.diagnosis : {};
    const simulation = calculateLeadSimulation(monthlyContacts, conversionRate, averageTicket, args.simulation || {});

    const db = await pool.connect();
    try {
      await db.query('BEGIN');
      if (marketId) {
        const m = (await db.query('SELECT 1 FROM aln_business_markets WHERE id = $1 AND owner_email = $2', [marketId, owner])).rowCount;
        if (!m) throw businessError('Mercado selecionado inválido.');
      }
      if (infrastructureId) {
        const inf = (await db.query('SELECT 1 FROM aln_business_infrastructures WHERE id = $1 AND owner_email = $2', [infrastructureId, owner])).rowCount;
        if (!inf) throw businessError('Infraestrutura selecionada inválida.');
      }
      if (offerId) {
        const off = (await db.query('SELECT 1 FROM aln_business_offers WHERE id = $1 AND owner_email = $2', [offerId, owner])).rowCount;
        if (!off) throw businessError('Oferta selecionada inválida.');
      }

      let leadId;
      if (args.id) {
        const id = businessId(args.id);
        const revision = mapRevision(args.revision);
        await db.query('SELECT pg_advisory_xact_lock(hashtextextended($1,0))', [`lead:${id}`]);
        const found = (await db.query('SELECT revision FROM aln_business_leads WHERE id = $1 AND owner_email = $2 FOR UPDATE', [id, owner])).rows[0];
        if (!found) throw businessError('Lead indisponível.', 404);
        if (found.revision !== revision) throw businessError('O lead foi alterado em outra sessão. Recarregue para revisar.', 409);

        await db.query(`
          UPDATE aln_business_leads 
          SET name = $1, contact_name = $2, contact_phone = $3, contact_email = $4,
              market_id = $5, status = $6, monthly_contacts = $7, conversion_rate = $8,
              average_ticket = $9, diagnosis = $10, simulation = $11, notes = $12,
              niche = $13, infrastructure_id = $14, offer_id = $15, indicated_plan = $16,
              next_step = $17, next_step_date = $18,
              revision = revision + 1, updated_at = now()
          WHERE id = $19 AND owner_email = $20
        `, [
          name, contactName, contactPhone, contactEmail, marketId, status,
          monthlyContacts, conversionRate, averageTicket, JSON.stringify(diagnosis),
          JSON.stringify(simulation), notes, niche, infrastructureId, offerId,
          indicatedPlan, nextStep, nextStepDate, id, owner
        ]);
        leadId = id;
      } else {
        const inserted = (await db.query(`
          INSERT INTO aln_business_leads (
            owner_email, name, contact_name, contact_phone, contact_email,
            market_id, status, monthly_contacts, conversion_rate, average_ticket,
            diagnosis, simulation, notes, niche, infrastructure_id, offer_id,
            indicated_plan, next_step, next_step_date
          ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19)
          RETURNING id
        `, [
          owner, name, contactName, contactPhone, contactEmail,
          marketId, status, monthlyContacts, conversionRate, averageTicket,
          JSON.stringify(diagnosis), JSON.stringify(simulation), notes,
          niche, infrastructureId, offerId, indicatedPlan, nextStep, nextStepDate
        ])).rows[0];
        leadId = inserted.id;
      }

      const fullRow = (await db.query(`
        SELECT l.*, 
               m.name AS market_name,
               i.name AS infrastructure_name,
               o.name AS offer_name
        FROM aln_business_leads l 
        LEFT JOIN aln_business_markets m ON m.id = l.market_id AND m.owner_email = l.owner_email 
        LEFT JOIN aln_business_infrastructures i ON i.id = l.infrastructure_id AND i.owner_email = l.owner_email 
        LEFT JOIN aln_business_offers o ON o.id = l.offer_id AND o.owner_email = l.owner_email 
        WHERE l.id = $1 AND l.owner_email = $2
      `, [leadId, owner])).rows[0];

      await db.query('COMMIT');
      return fullRow;
    } catch (err) {
      await db.query('ROLLBACK');
      throw err;
    } finally {
      db.release();
    }
  };

  const remove = async (owner, args) => {
    const id = businessId(args.id);
    const result = await pool.query('DELETE FROM aln_business_leads WHERE id = $1 AND owner_email = $2', [id, owner]);
    if (result.rowCount === 0) throw businessError('Lead não encontrado para exclusão.', 404);
    return { success: true };
  };

  return { list, get, save, remove };
};
