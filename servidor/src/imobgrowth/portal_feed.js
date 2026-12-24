// ImobGrowth — feed de imóveis para portais (ZAP, VivaReal, OLX), formato VRSync (XML).
// Melhor esforço: valide o XML na ferramenta de teste do portal antes de cadastrar a URL.
// O e-mail do corretor só entra no feed (público) depois que ele ativa as integrações: o portal exige.

import crypto from 'node:crypto';

const TYPES = {
  apartment: { usage: 'Residential', type: 'Residential / Apartment' },
  house: { usage: 'Residential', type: 'Residential / Home' },
  condo_house: { usage: 'Residential', type: 'Residential / Condo' },
  land: { usage: 'Residential', type: 'Residential / Land Lot' },
  studio: { usage: 'Residential', type: 'Residential / Studio' },
  farm: { usage: 'Residential', type: 'Residential / Farm Ranch' },
  commercial: { usage: 'Commercial', type: 'Commercial / Business' },
};

// Remove caracteres inválidos em XML 1.0 e escapa os especiais.
const esc = (v) =>
  String(v ?? '')
    // eslint-disable-next-line no-control-regex
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F￾￿]/g, '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');

const num = (v) => Number(v) || 0;
const money = (v) => num(v).toFixed(2);
const area = (tag, v) => `<${tag} unit="square metres">${Math.round(num(v))}</${tag}>`;
const photosOf = (p) => (Array.isArray(p.photoUrls) ? p.photoUrls : []).filter((u) => typeof u === 'string' && u.trim());

/** ListingID aceita até 50 caracteres; slugs longos são encurtados com um sufixo estável. */
export function listingId(slug) {
  const s = String(slug ?? '');
  if (s.length <= 50) return s;
  return `${s.slice(0, 41)}-${crypto.createHash('sha1').update(s).digest('hex').slice(0, 8)}`;
}

/** Vai no feed, mas o Grupo OLX pode recusar ou alterar o anúncio. */
export function listingWarnings(p) {
  const warnings = [];
  const photos = photosOf(p);
  const title = String(p.title || '').trim();
  if (String(p.zipCode || '').length !== 8) warnings.push('Sem CEP');
  if (photos.length < 5) warnings.push('Menos de 5 fotos');
  if (photos.some((u) => !/\.jpe?g($|\?)/i.test(u))) warnings.push('Há foto que não é JPG');
  if (String(p.description || '').trim().length < 50) warnings.push('Descrição com menos de 50 caracteres');
  if (title.length < 10) warnings.push('Título com menos de 10 caracteres');
  return warnings;
}

/**
 * Por que o imóvel não vai para o feed? Retorna uma lista de motivos (vazia = pronto).
 * Só entram imóveis disponíveis, com preço, foto, cidade e tipo reconhecido.
 */
export function listingIssues(p) {
  const issues = [];
  if (p.status !== 'available') return ['Não está disponível'];
  if (p.pendingApproval) return ['Aguardando aprovação'];
  if (p.purpose === 'season') return ['Temporada não vai para os portais'];
  if (!TYPES[p.propertyType]) issues.push('Tipo de imóvel não aceito pelos portais');
  if (!(num(p.price) > 0)) issues.push('Sem preço');
  if (!photosOf(p).length) issues.push('Sem foto');
  if (!String(p.city || '').trim()) issues.push('Sem cidade');
  return issues;
}

/**
 * @param {object} o
 * @param {object} o.tenant      tenant público (name, whatsapp, creci, logoUrl, slug)
 * @param {object[]} o.properties imóveis (camelCase)
 * @param {(p: object) => string} o.propertyUrl   URL pública do imóvel
 * @param {(u: string) => string} [o.assetUrl]    torna a URL de foto absoluta
 * @param {Date} [o.now]
 */
export function buildVrSyncXml({ tenant, properties, propertyUrl, assetUrl = (u) => u, contactEmail = null, now = new Date() }) {
  const items = properties.filter((p) => listingIssues(p).length === 0);
  const phone = String(tenant.whatsapp || '').replace(/\D/g, '');
  const listings = items.map((p) => {
    const t = TYPES[p.propertyType];
    const rent = p.purpose === 'rent';
    const media = photosOf(p)
      .slice(0, 50)
      .map((u, i) => `<Item medium="image"${i === 0 ? ' primary="true"' : ''}>${esc(assetUrl(u))}</Item>`)
      .join('');
    const price = rent
      ? `<RentalPrice currency="BRL" period="Monthly">${money(p.price)}</RentalPrice>`
      : `<ListPrice currency="BRL">${money(p.price)}</ListPrice>`;
    return [
      '<Listing>',
      `<ListingID>${esc(listingId(p.slug))}</ListingID>`,
      `<Title>${esc(String(p.title ?? '').slice(0, 100))}</Title>`,
      `<TransactionType>${rent ? 'For Rent' : 'For Sale'}</TransactionType>`,
      `<DetailViewUrl>${esc(propertyUrl(p))}</DetailViewUrl>`,
      `<Media>${media}</Media>`,
      '<Details>',
      `<UsageType>${t.usage}</UsageType>`,
      `<PropertyType>${t.type}</PropertyType>`,
      p.description ? `<Description>${esc(p.description.slice(0, 3000))}</Description>` : '',
      price,
      num(p.condoFee) > 0 ? `<PropertyAdministrationFee currency="BRL">${money(p.condoFee)}</PropertyAdministrationFee>` : '',
      num(p.iptu) > 0 ? `<YearlyTax currency="BRL">${money(p.iptu)}</YearlyTax>` : '',
      num(p.areaM2) > 0 ? area(p.propertyType === 'land' || p.propertyType === 'farm' ? 'LotArea' : 'LivingArea', p.areaM2) : '',
      num(p.bedrooms) > 0 ? `<Bedrooms>${Math.round(num(p.bedrooms))}</Bedrooms>` : '',
      num(p.bathrooms) > 0 ? `<Bathrooms>${Math.round(num(p.bathrooms))}</Bathrooms>` : '',
      num(p.suites) > 0 ? `<Suites>${Math.round(num(p.suites))}</Suites>` : '',
      num(p.parkingSpots) > 0 ? `<Garage type="Parking Space">${Math.round(num(p.parkingSpots))}</Garage>` : '',
      '</Details>',
      `<Location displayAddress="${p.address ? 'All' : 'Neighborhood'}">`,
      '<Country abbreviation="BR">Brasil</Country>',
      p.state ? `<State abbreviation="${esc(p.state)}">${esc(p.state)}</State>` : '',
      `<City>${esc(p.city)}</City>`,
      p.neighborhood ? `<Neighborhood>${esc(p.neighborhood)}</Neighborhood>` : '',
      p.address ? `<Address>${esc(p.address)}</Address>` : '',
      p.zipCode ? `<PostalCode>${esc(p.zipCode)}</PostalCode>` : '',
      '</Location>',
      '<ContactInfo>',
      `<Name>${esc(tenant.name)}</Name>`,
      contactEmail ? `<Email>${esc(contactEmail)}</Email>` : '',
      tenant.logoUrl ? `<Logo>${esc(assetUrl(tenant.logoUrl))}</Logo>` : '',
      phone ? `<Telephone>${esc(phone)}</Telephone>` : '',
      '</ContactInfo>',
      '</Listing>',
    ].join('');
  });

  const xml =
    '<?xml version="1.0" encoding="UTF-8"?>' +
    '<ListingDataFeed xmlns="http://www.vivareal.com/schemas/1.0/VRSync" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" ' +
    'xsi:schemaLocation="http://www.vivareal.com/schemas/1.0/VRSync http://xml.vivareal.com/vrsync.xsd">' +
    `<Header><Provider>ImobGrowth</Provider><PublishDate>${now.toISOString()}</PublishDate></Header>` +
    `<Listings>${listings.join('')}</Listings></ListingDataFeed>`;
  return { xml, count: items.length };
}
