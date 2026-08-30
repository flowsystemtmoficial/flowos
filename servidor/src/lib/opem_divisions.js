const ADULT_WEIGHT_CLASSES = [
  { label: 'Galo', max: 57.5 },
  { label: 'Pluma', max: 64 },
  { label: 'Pena', max: 70 },
  { label: 'Leve', max: 76 },
  { label: 'Médio', max: 82.3 },
  { label: 'Meio-Pesado', max: 88.3 },
  { label: 'Pesado', max: 94.3 },
  { label: 'Super-Pesado', max: 100.5 },
  { label: 'Pesadíssimo', max: Infinity },
];

const WEIGHT_LABELS = new Set(ADULT_WEIGHT_CLASSES.map((c) => c.label.toLowerCase()));

function normalizeModality(modality) {
  const raw = (modality || '').trim().toUpperCase();
  if (!raw) return 'GI';
  if (raw.includes('NO-GI') || raw.includes('NOGI') || raw === 'NO GI') return 'NO-GI';
  if (raw.includes('KIDS')) return 'KIDS';
  if (raw.includes('MASTER')) return 'MASTER';
  if (raw.includes('ABSOLUTO')) return 'ABSOLUTO';
  if (raw.includes('GI')) return 'GI';
  return raw;
}

function calcAge(birthDate, referenceDate = new Date()) {
  if (!birthDate) return null;
  const birth = birthDate instanceof Date ? birthDate : new Date(birthDate);
  if (Number.isNaN(birth.getTime())) return null;
  const ref = referenceDate instanceof Date ? referenceDate : new Date(referenceDate);
  let age = ref.getFullYear() - birth.getFullYear();
  const monthDiff = ref.getMonth() - birth.getMonth();
  if (monthDiff < 0 || (monthDiff === 0 && ref.getDate() < birth.getDate())) {
    age -= 1;
  }
  return age;
}

export function resolveAgeGroup(birthDate, modality, referenceDate = new Date()) {
  const mod = normalizeModality(modality);
  if (mod === 'KIDS') {
    const age = calcAge(birthDate, referenceDate);
    if (age == null) return 'Infantil';
    if (age <= 5) return '4-5 anos';
    if (age <= 7) return '6-7 anos';
    if (age <= 9) return '8-9 anos';
    if (age <= 11) return '10-11 anos';
    if (age <= 13) return '12-13 anos';
    if (age <= 15) return '14-15 anos';
    return 'Juvenil';
  }
  if (mod === 'MASTER') {
    const age = calcAge(birthDate, referenceDate);
    if (age == null) return 'Master';
    if (age >= 41) return 'Master 5 (41+)';
    if (age >= 36) return 'Master 4 (36-40)';
    if (age >= 30) return 'Master 1-3 (30-35)';
    return 'Adulto';
  }
  if (mod === 'ABSOLUTO') return 'Absoluto';
  return 'Adulto';
}

export function resolveWeightClass(weight, modality, ageGroup) {
  const mod = normalizeModality(modality);
  if (mod === 'ABSOLUTO') return 'Absoluto';

  const raw = (weight || '').toString().trim();
  if (!raw) return 'Sem peso';

  const lower = raw.toLowerCase();
  for (const label of WEIGHT_LABELS) {
    if (lower === label || lower.includes(label)) {
      return ADULT_WEIGHT_CLASSES.find((c) => c.label.toLowerCase() === label)?.label || raw;
    }
  }

  const kg = parseFloat(raw.replace(',', '.').replace(/[^\d.]/g, ''));
  if (Number.isNaN(kg)) return raw;

  for (const cls of ADULT_WEIGHT_CLASSES) {
    if (kg <= cls.max) return cls.label;
  }
  return 'Pesadíssimo';
}

export function normalizeBelt(belt) {
  const raw = (belt || '').trim();
  return raw || 'Sem faixa';
}

export function buildDivisionKey(registration, member, referenceDate = new Date()) {
  const modality = normalizeModality(registration.modality);
  const belt = normalizeBelt(registration.belt);
  const ageGroup = resolveAgeGroup(member?.birth_date ?? member?.birthDate, modality, referenceDate);
  const weightClass = resolveWeightClass(registration.weight, modality, ageGroup);
  return `${modality}|${belt}|${weightClass}|${ageGroup}`;
}

export function buildDivisionLabel(divisionKey) {
  const [modality, belt, weightClass, ageGroup] = divisionKey.split('|');
  return `${modality} · ${belt} · ${weightClass} · ${ageGroup}`;
}

export function isRegistrationEligible(row) {
  const status = row.status || row.reg_status || '';
  const paymentStatus = row.payment_status || '';
  const pricePaid = row.price_paid_cents;
  if (['cancelled', 'waitlist'].includes(status)) return false;
  if (paymentStatus === 'paid' || status === 'paid') return true;
  if (pricePaid != null && pricePaid > 0 && ['confirmed', 'checked_in', 'pending'].includes(status)) return true;
  return ['confirmed', 'checked_in'].includes(status);
}

export function groupRegistrationsByDivision(registrations, membersByRegId = new Map()) {
  const groups = new Map();
  for (const reg of registrations) {
    if (!isRegistrationEligible(reg)) continue;
    const member = membersByRegId.get(reg.reg_id || reg._id || reg.id) || {
      birth_date: reg.birth_date,
      birthDate: reg.birth_date,
    };
    const key = buildDivisionKey(
      { modality: reg.modality, belt: reg.belt, weight: reg.weight },
      member
    );
    if (!groups.has(key)) {
      groups.set(key, {
        divisionKey: key,
        divisionLabel: buildDivisionLabel(key),
        registrations: [],
      });
    }
    groups.get(key).registrations.push(reg);
  }
  return [...groups.values()].sort((a, b) => a.divisionLabel.localeCompare(b.divisionLabel, 'pt-BR'));
}

export const WEIGHT_CLASS_OPTIONS = ADULT_WEIGHT_CLASSES.map((c) => c.label);
