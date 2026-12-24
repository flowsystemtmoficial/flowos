// Conta de demonstração do ImobGrowth com dados fictícios. Usa os handlers do app para valer as regras.
//   node scripts/admin/seed-imobgrowth-demo.mjs            publica o ERP no plano e cria a demo
//   node scripts/admin/seed-imobgrowth-demo.mjs --remove   apaga a demo (o plano não é desfeito)
// Não envia e-mail, push nem WhatsApp. As senhas são aleatórias e descartadas: defina a do gestor no Triforce.

import crypto from 'node:crypto';
import fs from 'node:fs';
import bcrypt from 'bcrypt';
import { pool } from '../../src/db.js';
import { createImobService } from '../../src/imobgrowth/service.js';

const SLUG = 'demo-imobiliaria';
const PLAN = 'imobgrowth';
const MANAGER = { username: 'demo.imobiliaria', email: 'gestor.demo@example.com', name: 'Marina Prado (Demo)' };

const imob = createImobService({ db: pool, getEmail: async (req) => req.email, toClient: (row) => row });
const handlers = { ...imob.queries, ...imob.mutations };
const as = (email) => (name, args = {}) => {
  const handler = handlers[`imob:${name}`];
  if (!handler) throw new Error(`Handler inexistente: ${name}`);
  return handler({ email }, args);
};
const q = async (sql, params = []) => (await pool.query(sql, params)).rows;

const DAY = 86400000;
const ago = (days, hour = 10) => {
  const d = new Date(Date.now() - days * DAY);
  d.setUTCHours(hour + 3, (days * 7) % 60, 0, 0);
  // Dias negativos são datas futuras; só o passado é limitado a agora.
  return days >= 0 && d > new Date() ? new Date() : d;
};
const isoDay = (d) => d.toLocaleDateString('en-CA', { timeZone: 'America/Sao_Paulo' });
const TODAY = isoDay(new Date());
const monthStart = (back) => {
  const d = new Date(`${TODAY.slice(0, 7)}-01T12:00:00Z`);
  d.setUTCMonth(d.getUTCMonth() - back);
  return d.toISOString().slice(0, 10);
};
const addDays = (days) => isoDay(new Date(Date.now() + days * DAY));
const phone = (n) => `(88) 90000-${String(n).padStart(4, '0')}`;
const document = (n) => String(n).padStart(11, '0');
const photo = (id) => `https://images.unsplash.com/photo-${id}?w=1200`;
const pick = (list, i) => list[i % list.length];
const unusableHash = () => bcrypt.hash(crypto.randomBytes(32).toString('hex'), 12);

const HOUSES = ['1568605114967-8130f3a36994', '1570129477492-45c003edd2be', '1564013799919-ab600027ffc6', '1580587771525-78b9dba3b914', '1600596542815-ffad4c1539a9', '1600585154340-be6161a56a0c', '1512917774080-9991f1c4c750', '1613490493576-7fde63acd811', '1613977257363-707ba9348227', '1600047509807-ba8f99d2cdde'];
const INSIDE = ['1502672260266-1c1ef2d93688', '1522708323590-d24dbb6b0267', '1560448204-e02f11c3d0e2', '1493809842364-78817add7ffb', '1484154218962-a197022b5858', '1505691938895-1758d7feb511', '1600607687939-ce8a6c25118c', '1556912172-45b7abe8b7e1'];
const LAND = ['1500382017468-9049fed747ef', '1500076656116-558758c991c1'];
const WORK = ['1497366216548-37526070297c', '1441986300917-64674bd600d8'];

// [título, finalidade, tipo, preço, área, quartos, suítes, banheiros, vagas, bairro, status]
const PROPERTIES = [
  ['Casa com quintal no Centro', 'sale', 'house', 320000, 160, 3, 1, 2, 2, 'Centro', 'available'],
  ['Casa em condomínio Jardim das Palmeiras', 'sale', 'condo_house', 690000, 230, 4, 2, 4, 3, 'Jardim das Palmeiras', 'available'],
  ['Apartamento com varanda na Praça Norte', 'sale', 'apartment', 285000, 78, 2, 1, 2, 1, 'Praça Norte', 'available'],
  ['Lote plano de esquina no Mirante', 'sale', 'land', 95000, 300, 0, 0, 0, 0, 'Mirante', 'available'],
  ['Lote no Loteamento Boa Vista', 'sale', 'land', 62000, 200, 0, 0, 0, 0, 'Boa Vista', 'available'],
  ['Sítio com açude e casa sede', 'sale', 'farm', 540000, 30000, 3, 1, 2, 4, 'Zona Rural', 'available'],
  ['Sala comercial na avenida principal', 'sale', 'commercial', 210000, 55, 0, 0, 1, 1, 'Centro', 'available'],
  ['Casa alto padrão com piscina', 'sale', 'house', 980000, 320, 4, 4, 5, 4, 'Alto da Serra', 'available'],
  ['Studio mobiliado perto da faculdade', 'sale', 'studio', 145000, 32, 1, 0, 1, 1, 'Universitário', 'available'],
  ['Casa nova no Parque Verde', 'sale', 'house', 255000, 110, 2, 1, 2, 2, 'Parque Verde', 'available'],
  ['Cobertura duplex com vista', 'sale', 'apartment', 760000, 190, 3, 2, 3, 2, 'Praça Norte', 'available'],
  ['Lote em condomínio fechado', 'sale', 'land', 180000, 360, 0, 0, 0, 0, 'Jardim das Palmeiras', 'reserved'],
  ['Casa reformada na Vila Esperança', 'sale', 'house', 198000, 95, 2, 0, 1, 1, 'Vila Esperança', 'sold'],
  ['Apartamento 3 quartos no Residencial Sol', 'sale', 'apartment', 340000, 92, 3, 1, 2, 2, 'Centro', 'hidden'],
  ['Apartamento para alugar no Centro', 'rent', 'apartment', 1400, 70, 2, 1, 2, 1, 'Centro', 'available'],
  ['Casa para alugar no Parque Verde', 'rent', 'house', 1800, 120, 3, 1, 2, 2, 'Parque Verde', 'available'],
  ['Loja na rua do comércio', 'rent', 'commercial', 2500, 90, 0, 0, 1, 0, 'Centro', 'available'],
  ['Kitnet mobiliada no Universitário', 'rent', 'studio', 750, 28, 1, 0, 1, 0, 'Universitário', 'available'],
  ['Casa com área gourmet para locação', 'rent', 'house', 2200, 150, 3, 1, 3, 2, 'Alto da Serra', 'available'],
  ['Apartamento novo na Praça Norte', 'rent', 'apartment', 1650, 75, 2, 1, 2, 1, 'Praça Norte', 'available'],
  ['Sala para escritório com recepção', 'rent', 'commercial', 1200, 45, 0, 0, 1, 1, 'Centro', 'available'],
  ['Casa simples perto da escola', 'rent', 'house', 950, 80, 2, 0, 1, 1, 'Vila Esperança', 'available'],
  ['Apartamento compacto no Mirante', 'rent', 'apartment', 1100, 50, 1, 0, 1, 1, 'Mirante', 'available'],
  ['Casa de praia para temporada', 'season', 'house', 450, 140, 3, 2, 3, 2, 'Praia do Farol', 'available'],
];

const NAMES = ['Ana Beatriz', 'Bruno Lima', 'Carla Nunes', 'Diego Rocha', 'Elaine Souza', 'Fábio Teixeira', 'Gabriela Melo', 'Heitor Alves', 'Isabela Freitas', 'João Pedro', 'Karina Barros', 'Lucas Martins', 'Mariana Costa', 'Nelson Farias', 'Olívia Ramos', 'Paulo Henrique', 'Quitéria Gomes', 'Rafael Duarte', 'Sabrina Moura', 'Tiago Pinheiro', 'Úrsula Viana', 'Vinícius Sales', 'Wesley Cardoso', 'Yasmin Lopes'];
const SURNAMES = ['(Demo)', 'Demo', 'Teste'];
const MESSAGES = ['Quero saber se aceita financiamento.', 'Posso visitar no sábado?', 'Qual o valor de entrada?', 'O preço é negociável?', 'Procuro algo perto do centro.', 'Aceita veículo na troca?'];
const NOTES = ['Cliente pediu fotos da área externa.', 'Renda aprovada na simulação.', 'Prefere contato à tarde.', 'Vai conversar com a família antes de decidir.'];

async function publishErp(admin, backupDir) {
  const [row] = await q('SELECT draft, published FROM ig_plan_catalog WHERE id = 1');
  if (!row?.published) throw new Error('Nenhum catálogo publicado.');
  if (row.published.plans.find((p) => p.id === PLAN)?.items?.erp) return console.log('ERP já publicado no plano.');
  fs.mkdirSync(backupDir, { recursive: true });
  fs.writeFileSync(`${backupDir}/plan_catalog.json`, JSON.stringify(row, null, 2));

  const catalog = structuredClone(row.published);
  const erpRow = row.draft?.rows?.find((r) => r.id === 'erp') ?? { id: 'erp', moduleId: null, label: 'ERP de aluguéis: contratos, cobranças, repasses e financeiro' };
  // Só a linha do ERP pode estar pendente no rascunho; outra mudança não publicada vai para o Gabriel decidir.
  const pending = { ...row.draft, rows: (row.draft?.rows ?? []).filter((r) => r.id !== 'erp') };
  const stable = (v) => JSON.stringify(v, (_, x) => (x && typeof x === 'object' && !Array.isArray(x) ? Object.fromEntries(Object.entries(x).sort()) : x));
  if (stable(pending) !== stable(row.published)) throw new Error('O rascunho tem outras mudanças não publicadas. Nada foi publicado.');
  if (!catalog.rows.some((r) => r.id === 'erp')) catalog.rows.push(erpRow);
  catalog.plans.find((p) => p.id === PLAN).items.erp = true;
  await admin('adminPublishPlanCatalog', { catalog });
  console.log(`ERP publicado no plano. Backup em ${backupDir}/plan_catalog.json`);
}

async function remove(admin) {
  const [tenant] = await q('SELECT id FROM ig_tenants WHERE slug = $1', [SLUG]);
  if (!tenant) return console.log('Demo não existe.');
  // Contratos baixados bloqueiam a exclusão do cliente: saem antes (parcelas e repasses vão junto).
  await q('DELETE FROM ig_rent_contracts WHERE tenant_id = $1', [tenant.id]);
  const preview = await admin('adminDbDeletePreview', { table: 'ig_tenants', id: tenant.id });
  await admin('adminDbDelete', { table: 'ig_tenants', id: tenant.id, confirm: preview.requireText });
  // Libera os nomes de usuário e e-mails fictícios para uma nova carga.
  await q("DELETE FROM auth_users WHERE organization_slug = $1 AND role IN ('imobgrowth_admin', 'imobgrowth_corretor')", [SLUG]);
  console.log('Demo removida.');
}

async function seed(admin) {
  if ((await q('SELECT 1 FROM ig_tenants WHERE slug = $1', [SLUG])).length) throw new Error('A demo já existe. Use --remove antes.');
  if ((await q('SELECT 1 FROM auth_users WHERE username = $1 OR email = $2', [MANAGER.username, MANAGER.email])).length) {
    throw new Error('Já existe login com o nome ou e-mail da demo.');
  }

  const tenant = await admin('adminCreateTenant', {
    slug: SLUG,
    name: 'Imobiliária Horizonte (Demonstração)',
    appName: 'Horizonte Demo',
    ownerName: MANAGER.name,
    city: 'Itapipoca',
    creciState: 'CE',
    creci: '00000-DEMO',
    whatsapp: '5588900000000',
    primaryColor: '#0F766E',
    secondaryColor: '#F59E0B',
    about: 'Conta de demonstração do ImobGrowth. Imóveis, valores, pessoas e contatos são fictícios.',
    planId: PLAN,
    monthlyFee: 0,
    setupFee: 0,
    paymentStatus: 'cortesia',
    startedAt: monthStart(6),
    billingNotes: 'Conta de demonstração: não cobrar.',
  });

  await q(
    `INSERT INTO auth_users (username, email, password_hash, role, app, organization_slug, created_by, needs_password_change, active)
     VALUES ($1, $2, $3, 'imobgrowth_admin', 'imobgrowth', $4, 'seed-demo', false, true)`,
    [MANAGER.username, MANAGER.email, await unusableHash(), SLUG],
  );
  const manager = as(MANAGER.email);

  const brokers = [];
  for (const [i, name] of ['Caio Mendes (Demo)', 'Letícia Araújo (Demo)', 'Renan Oliveira (Demo)'].entries()) {
    const email = `corretor${i + 1}.demo@example.com`;
    await manager('addMember', { name, email });
    const [user] = await q('SELECT id::text AS id FROM auth_users WHERE email = $1', [email]);
    brokers.push(user.id);
  }
  await manager('getTeam');
  console.log('Cliente, gestor e 3 corretores criados.');

  // ── Imóveis ──
  const properties = [];
  for (const [i, [title, purpose, propertyType, price, areaM2, bedrooms, suites, bathrooms, parkingSpots, neighborhood, status]] of PROPERTIES.entries()) {
    const cover = propertyType === 'land' || propertyType === 'farm' ? LAND : propertyType === 'commercial' ? WORK : propertyType === 'studio' || propertyType === 'apartment' ? INSIDE : HOUSES;
    const photos = [photo(pick(cover, i))];
    if (cover === HOUSES || cover === INSIDE) photos.push(photo(pick(INSIDE, i + 3)), photo(pick(INSIDE, i + 5)));
    const created = await manager('createProperty', {
      title, purpose, propertyType, price, areaM2, bedrooms, suites, bathrooms, parkingSpots, neighborhood, status,
      seasonUnit: purpose === 'season' ? 'day' : undefined,
      city: 'Itapipoca', state: 'CE', address: `Rua Fictícia, ${100 + i * 10}`, photoUrls: photos,
      condoFee: propertyType === 'apartment' ? (purpose === 'rent' ? 220 : 380) : 0,
      iptu: propertyType === 'land' ? 0 : purpose === 'rent' ? 60 : 900,
      amenities: bedrooms >= 3 ? ['barbecue', 'yard', 'pool', 'gourmet'].slice(0, 2 + (i % 3)) : ['pets', 'balcony'],
      description: `${title}. Anúncio fictício, criado para demonstrar o ImobGrowth. Bairro ${neighborhood}, com fácil acesso a comércio e escolas.`,
      featured: i % 5 === 0, exclusive: i % 7 === 0,
    });
    await manager('savePropertyOwner', {
      propertyId: created.id, ownerName: `Proprietário Demo ${i + 1}`, ownerPhone: phone(500 + i),
      ownerEmail: `proprietario${i + 1}@example.com`, captorId: pick(brokers, i), commissionPercent: purpose === 'sale' ? 5 : 10,
    });
    await q('UPDATE ig_properties SET created_at = $2, updated_at = $3 WHERE id = $1', [created.id, ago(i < 8 ? i * 2 : i * 6), ago(i % 10)]);
    properties.push({ id: created.id, title, purpose, price, status, neighborhood });
  }
  console.log(`${properties.length} imóveis.`);

  // ── Funil ──
  const forSale = properties.filter((p) => p.purpose === 'sale' && p.status === 'available');
  const stages = ['novo', 'novo', 'em_contato', 'em_contato', 'visita', 'visita', 'proposta', 'fechado', 'perdido', 'perdido'];
  const sources = ['form', 'form', 'olx', 'whatsapp', 'manual', 'integracao', 'form'];
  const leads = [];
  let accepted = 0;
  for (let i = 0; i < 60; i++) {
    const stage = pick(stages, i);
    const age = stage === 'novo' ? i % 4 : 3 + ((i * 11) % 170);
    const property = i % 4 === 3 ? pick(properties, i) : pick(forSale, i);
    const source = pick(sources, i);
    const owner = pick(brokers, i);
    const lead = await manager('createLead', {
      name: `${pick(NAMES, i)} ${pick(SURNAMES, Math.floor(i / NAMES.length))}`,
      phone: phone(1000 + i), email: `cliente${i + 1}@example.com`, message: pick(MESSAGES, i),
      propertyId: property.id, purpose: property.purpose, channel: pick(['ligacao', 'indicacao', 'plantao', 'portal', 'instagram'], i),
    });
    // Direto no banco: o assignLead registraria uma "transferência" que não existiu.
    await q('UPDATE ig_leads SET assigned_to = $2, assigned_at = NOW() WHERE id = $1', [lead.id, owner]);

    if (stage !== 'novo') await manager('addLeadNote', { id: lead.id, text: pick(NOTES, i) });
    if (stage === 'em_contato' || stage === 'visita') await manager('updateLead', { id: lead.id, status: stage });
    if (stage === 'visita' || stage === 'proposta' || stage === 'fechado') {
      const past = i % 3 === 0;
      const visit = await manager('createTask', { leadId: lead.id, kind: 'visit', title: `Visita: ${property.title}`, dueAt: ago(past ? age - 1 : -(1 + (i % 6)), 15).toISOString() });
      if (past || stage !== 'visita') {
        await manager('setTaskDone', { id: visit.id });
        await q('UPDATE ig_tasks SET done_at = $2, due_at = $2 WHERE id = $1', [visit.id, ago(Math.max(age - 2, 0), 15)]);
      }
    }
    if ((stage === 'proposta' || stage === 'fechado' || (stage === 'perdido' && i % 20 === 8)) && property.purpose === 'sale') {
      // Só aceita venda em imóvel disponível e ainda sem negócio fechado.
      const target = stage === 'fechado' ? forSale[accepted % forSale.length] : property;
      const proposal = await manager('createProposal', {
        leadId: lead.id, propertyId: target.id, amount: Math.round(target.price * 0.95),
        commissionPercent: 5, brokerPercent: 40, validUntil: addDays(10), conditions: 'Entrada de 20% e financiamento bancário.',
      });
      if (stage !== 'proposta') {
        await manager('decideProposal', { id: proposal.id, status: stage === 'fechado' ? 'accepted' : 'rejected' });
        if (stage === 'fechado') accepted++;
      }
      const decided = ago(stage === 'fechado' ? accepted * 17 : Math.max(age - 3, 0));
      await q('UPDATE ig_proposals SET created_at = $2, decided_at = CASE WHEN decided_at IS NULL THEN NULL ELSE $2::timestamptz END WHERE id = $1', [proposal.id, decided]);
    }
    if (stage === 'fechado') await manager('updateLead', { id: lead.id, status: 'fechado' });
    if (stage === 'perdido') await manager('updateLead', { id: lead.id, status: 'perdido', lostReason: pick(['preco', 'credito', 'outro_lugar', 'sem_resposta', 'desistiu'], i) });
    if (stage !== 'fechado' && stage !== 'perdido' && i % 2 === 0) {
      // Retornos atrasados, de hoje e futuros.
      await manager('createTask', { leadId: lead.id, kind: 'followup', title: 'Retornar contato', dueAt: ago(pick([2, 0, -2, -5], i / 2), 16).toISOString() });
    }

    const created = ago(age, 8 + (i % 10));
    const answered = stage === 'novo' && i % 3 !== 0 ? null : new Date(Math.min(created.getTime() + (5 + ((i * 13) % 200)) * 60000, Date.now()));
    await q(
      `UPDATE ig_leads SET source = $2, created_at = $3, updated_at = $4, first_response_at = $5, response_tracked = TRUE WHERE id = $1`,
      [lead.id, source, created, answered ?? created, answered],
    );
    await q(
      `UPDATE ig_lead_events e SET created_at = LEAST(NOW(), $2::timestamptz + (s.n * INTERVAL '2 hours'))
         FROM (SELECT id, row_number() OVER (ORDER BY created_at) - 1 AS n FROM ig_lead_events WHERE lead_id = $1) s
        WHERE e.id = s.id`,
      [lead.id, created],
    );
    leads.push({ id: lead.id, stage, property });
  }
  // Imóveis das vendas mais antigas já constam como vendidos.
  await q(
    `UPDATE ig_properties p SET status = 'sold' WHERE p.tenant_id = $1 AND p.id IN
       (SELECT property_id FROM ig_proposals WHERE tenant_id = $1 AND status = 'accepted' ORDER BY decided_at ASC LIMIT 3)`,
    [tenant.id],
  );
  console.log(`${leads.length} leads, com tarefas e propostas.`);

  await manager('saveGoals', { captures: 12, clients: 30, visits: 15, proposals: 8, sales: 4 });

  const visible = await q("SELECT id FROM ig_properties WHERE tenant_id = $1 AND status = 'available' AND purpose = 'sale' LIMIT 6", [tenant.id]);
  for (const lead of leads.filter((l) => l.stage === 'em_contato' || l.stage === 'visita').slice(0, 4)) {
    await manager('saveSelection', { leadId: lead.id, propertyIds: visible.slice(0, 3).map((p) => p.id), message: 'Separei estas opções para você.' });
  }

  // ── Site: blog, equipe no site e estatísticas ──
  const posts = [
    ['Como financiar o primeiro imóvel', 'Entrada, parcelas e documentos, explicados sem complicação.'],
    ['Comprar lote ou casa pronta?', 'O que pesar antes de decidir.'],
    ['Documentos para alugar um imóvel', 'A lista que agiliza a aprovação.'],
    ['5 cuidados antes de fechar negócio', 'Evite surpresas na hora de assinar.'],
  ];
  for (const [i, [title, excerpt]] of posts.entries()) {
    await manager('savePost', {
      title, excerpt, published: true, coverUrl: photo(HOUSES[i]),
      body: `${excerpt}\n\nEste é um artigo fictício da conta de demonstração.\n\nConverse com um corretor, compare as opções e confira a documentação antes de assinar.`,
    });
  }
  await manager('saveSiteExtras', { teamOnSite: true, redirects: '' });

  const siteProperties = await q("SELECT id, title, neighborhood FROM ig_properties WHERE tenant_id = $1 AND status = 'available' ORDER BY created_at DESC", [tenant.id]);
  for (let back = 59; back >= 0; back--) {
    const day = isoDay(ago(back, 12));
    const volume = 6 + ((back * 7) % 11) + (back < 20 ? 5 : 0);
    await q('INSERT INTO ig_site_visits (tenant_id, day, property_id, views) VALUES ($1, $2, NULL, $3)', [tenant.id, day, volume]);
    for (let k = 0; k < 4; k++) {
      await q('INSERT INTO ig_site_visits (tenant_id, day, property_id, views) VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING', [tenant.id, day, pick(siteProperties, back + k * 3).id, 1 + ((back + k) % 5)]);
    }
    for (const [device, share] of [['mobile', 0.75], ['desktop', 0.2], ['tablet', 0.05]]) {
      await q('INSERT INTO ig_site_devices (tenant_id, day, device, views) VALUES ($1, $2, $3, $4)', [tenant.id, day, device, Math.max(1, Math.round(volume * share * 2))]);
    }
    for (let s = 0; s < Math.ceil(volume / 2); s++) {
      const id = crypto.randomUUID();
      const n = back * 31 + s;
      await q(
        `INSERT INTO ig_site_sessions (tenant_id, id, day, visitor, device, city, region, channel, started_at, duration_s, pages, form_viewed, form_started, form_sent, whatsapp)
         VALUES ($1, $2, $3, $4, $5, $6, 'CE', $7, $8, $9, $10, $11, $12, $13, $14)`,
        [tenant.id, id, day, crypto.randomBytes(16).toString('hex'), pick(['mobile', 'mobile', 'mobile', 'desktop', 'tablet'], n),
          pick(['Itapipoca', 'Itapipoca', 'Fortaleza', 'Trairi', 'Sobral'], n), pick(['direto', 'social', 'busca', 'whatsapp', 'portais', 'social'], n),
          ago(back, 8 + (n % 12)), 30 + ((n * 17) % 240), 1 + (n % 5), n % 3 === 0, n % 6 === 0, n % 12 === 0, n % 7 === 0],
      );
      await q('INSERT INTO ig_site_session_properties (tenant_id, session_id, property_id) VALUES ($1, $2, $3)', [tenant.id, id, pick(siteProperties, n).id]);
      if (n % 4 === 0) {
        await q(
          `INSERT INTO ig_site_searches (tenant_id, session_id, signature, day, purpose, property_type, bedrooms, query, results)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
          [tenant.id, id, `demo-${n}`, day, pick(['sale', 'sale', 'rent'], n), pick(['house', 'apartment', 'land'], n), n % 4,
            pick(['centro', 'lote', 'casa com quintal', 'piscina', ''], n), n % 9],
        );
      }
    }
  }
  console.log('Blog, seleções e estatísticas do site.');

  // ── ERP ──
  const people = [];
  for (let i = 0; i < 16; i++) {
    const owner = i < 8;
    const person = await manager('erpSavePerson', {
      name: `${owner ? 'Proprietário' : 'Inquilino'} Demo ${(i % 8) + 1} - ${pick(NAMES, i)}`, document: document(i + 1),
      email: `pessoa${i + 1}@example.com`, phone: phone(2000 + i), pixKey: `pessoa${i + 1}@example.com`, address: `Rua Fictícia, ${i + 1}`,
    });
    people.push(person.id);
  }
  await manager('erpSaveBankAccount', { name: 'Conta principal (Demo)', openingBalance: 12000 });
  const [bank] = await q('SELECT id FROM ig_bank_accounts WHERE tenant_id = $1', [tenant.id]);

  const rentals = properties.filter((p) => p.purpose === 'rent').slice(0, 8);
  const contracts = [];
  for (const [i, property] of rentals.entries()) {
    const startDate = `${monthStart(8 - i).slice(0, 8)}05`;
    const contract = await manager('erpCreateContract', {
      propertyId: property.id, renterId: people[8 + i], owners: [{ personId: people[i], sharePercent: 100 }],
      startDate, termMonths: 12, dueDay: pick([5, 10, 15, 20], i), rentAmount: property.price, condoAmount: i % 3 === 0 ? 220 : 0, iptuAmount: 60,
      adminFeePercent: 10, intermediationPercent: i % 2 === 0 ? 50 : 0, adjustIndex: 'igpm', guarantee: pick(['deposit', 'insurance', 'none'], i),
    });
    contracts.push(contract.id);
    const charges = await q("SELECT id, to_char(due_date, 'YYYY-MM-DD') AS due FROM ig_rent_charges WHERE contract_id = $1 ORDER BY due_date", [contract.id]);
    const overdue = charges.filter((c) => c.due < TODAY);
    // Dois contratos ficam com o último aluguel em atraso.
    for (const charge of i === 2 || i === 5 ? overdue.slice(0, -1) : overdue) {
      await manager('erpPayCharge', { id: charge.id, paidOn: charge.due, method: pick(['pix', 'boleto', 'transfer'], i) });
    }
    await manager('erpApplyChecklist', { contractId: contract.id, templateId: 'entrada' });
    const items = await q('SELECT id FROM ig_contract_checklist WHERE contract_id = $1 ORDER BY position', [contract.id]);
    for (const item of items.slice(0, 2 + (i % 4))) await manager('erpUpdateChecklistItem', { id: item.id, done: true });
  }
  // Repasses antigos pagos; os do último mês ficam pendentes.
  const payouts = await q(
    `SELECT o.id, to_char(h.paid_on, 'YYYY-MM-DD') AS paid_on FROM ig_owner_payouts o JOIN ig_rent_charges h ON h.id = o.charge_id
      WHERE o.tenant_id = $1 AND o.status = 'pending' AND h.paid_on < $2::date - 30`,
    [tenant.id, TODAY],
  );
  for (const payout of payouts) await manager('erpPayPayout', { id: payout.id, paidOn: payout.paid_on, method: 'pix' });

  await manager('erpFinanceOptions');
  const accounts = Object.fromEntries((await q('SELECT system_key, id FROM ig_accounts WHERE tenant_id = $1', [tenant.id])).map((a) => [a.system_key, a.id]));
  for (const [key, description, amount, day] of [
    ['office', 'Aluguel do escritório', 1800, '05'], ['payroll', 'Pró-labore e secretária', 3200, '07'],
    ['marketing', 'Anúncios e portais', 650, '12'], ['taxes', 'Simples Nacional', 480, '20'],
  ]) {
    await manager('erpSaveEntry', { accountId: accounts[key], description: `${description} (Demo)`, amount, dueDate: `${monthStart(5).slice(0, 8)}${day}`, repeat: 8, bankAccountId: bank.id });
  }
  for (let back = 5; back >= 0; back--) await manager('erpListEntries', { month: monthStart(back).slice(0, 7) });
  const due = await q(
    `SELECT id, to_char(due_date, 'YYYY-MM-DD') AS due FROM ig_entries WHERE tenant_id = $1 AND source IN ('manual', 'sale', 'broker')
        AND paid_on IS NULL AND due_date < $2::date - 3`,
    [tenant.id, TODAY],
  );
  for (const entry of due) await manager('erpSetEntryPaid', { id: entry.id, paidOn: entry.due, bankAccountId: bank.id });

  const notes = await manager('erpListNotes', { month: monthStart(1).slice(0, 7) });
  for (const [i, note] of notes.slice(0, 4).entries()) await manager('erpSaveNote', { ref: note.ref, number: `DEMO-${1000 + i}`, issuedOn: monthStart(0) });
  const sales = await q("SELECT id FROM ig_proposals WHERE tenant_id = $1 AND status = 'accepted' LIMIT 3", [tenant.id]);
  for (const [i, sale] of sales.entries()) await manager('erpSaveSaleDocuments', { proposalId: sale.id, sellerDocument: document(900 + i), buyerDocument: document(950 + i) });
  console.log(`${contracts.length} contratos, parcelas, repasses e financeiro.`);

  // ── Suporte ──
  const first = await manager('createTicket', { subject: 'Como mudo a cor do site?', message: 'Quero usar a cor da minha marca no site.' });
  await manager('createTicket', { subject: 'Importar imóveis de planilha', message: 'Tenho uma lista de imóveis em planilha. Como importo?' });
  await admin('adminReplyTicket', { id: first.id, reply: 'Abra Menu > Site e escolha a cor principal.' });

  const [counts] = await q(
    `SELECT (SELECT COUNT(*) FROM ig_properties WHERE tenant_id = $1) AS imoveis,
            (SELECT COUNT(*) FROM ig_leads WHERE tenant_id = $1) AS leads,
            (SELECT COUNT(*) FROM ig_tasks WHERE tenant_id = $1) AS tarefas,
            (SELECT COUNT(*) FROM ig_proposals WHERE tenant_id = $1) AS propostas,
            (SELECT COUNT(*) FROM ig_rent_contracts WHERE tenant_id = $1) AS contratos,
            (SELECT COUNT(*) FROM ig_rent_charges WHERE tenant_id = $1) AS parcelas,
            (SELECT COUNT(*) FROM ig_entries WHERE tenant_id = $1) AS lancamentos`,
    [tenant.id],
  );
  console.log('Pronto:', JSON.stringify(counts));
}

try {
  // O administrador pode ter o perfil de plataforma só como acesso extra (mesma regra do currentUser).
  const [row] = await q(`SELECT u.email FROM auth_users u WHERE u.active = true AND (u.role IN ('flowos_admin', 'alinhamento_admin')
      OR EXISTS (SELECT 1 FROM user_app_access a WHERE a.user_id = u.id AND a.app = 'flowos')) ORDER BY u.id LIMIT 1`);
  if (!row) throw new Error('Nenhum administrador da plataforma ativo.');
  await imob.ensureSchema();
  const admin = as(row.email);
  if (process.argv.includes('--remove')) await remove(admin);
  else {
    await publishErp(admin, `/root/flowos-deploy-backups/imobgrowth-demo-${Date.now()}`);
    await seed(admin);
  }
  process.exit(0);
} catch (err) {
  console.error('ERRO:', err.message, '\n', err.stack?.split('\n').slice(1, 6).join('\n'));
  process.exit(1);
}
