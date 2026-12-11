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

export function extractModalities(rawModality) {
  if (!rawModality) return ['GI'];
  const str = rawModality.toString().toUpperCase().trim();
  if (!str) return ['GI'];

  const parts = str.split(/[\+,\/&]|(?:\s+E\s+)/).map((p) => p.trim()).filter(Boolean);
  const result = new Set();
  for (const part of parts) {
    if (part.includes('NO-GI') || part.includes('NOGI') || part === 'NO GI') {
      result.add('NO-GI');
    } else if (part.includes('ABSOLUTO')) {
      result.add('ABSOLUTO');
    } else if (part.includes('KIDS')) {
      result.add('KIDS');
    } else if (part.includes('MASTER')) {
      result.add('MASTER');
    } else if (part.includes('GI')) {
      result.add('GI');
    } else {
      result.add(part);
    }
  }
  if (result.size === 0) return ['GI'];
  return [...result];
}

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

export function resolveAgeGroup(birthDate, modality, referenceDate = new Date(), belt = '') {
  const mod = normalizeModality(modality);
  if (mod === 'ABSOLUTO') return 'Absoluto';

  const age = calcAge(birthDate, referenceDate);
  const beltLower = (belt || '').toString().toLowerCase().trim();
  const isKidsBelt = ['cinza', 'amarela', 'laranja', 'verde'].some((b) => beltLower.includes(b));

  if (mod === 'KIDS' || isKidsBelt || (age != null && age <= 15)) {
    if (age == null) return isKidsBelt ? 'Infantil' : 'Infantil';
    if (age <= 5) return '4-5 anos';
    if (age <= 7) return '6-7 anos';
    if (age <= 9) return '8-9 anos';
    if (age <= 11) return '10-11 anos';
    if (age <= 13) return '12-13 anos';
    if (age <= 15) return '14-15 anos';
    return 'Juvenil';
  }

  if (age != null && age <= 17) {
    return 'Juvenil (16-17 anos)';
  }

  if (mod === 'MASTER' || (age != null && age >= 30)) {
    if (age == null) return 'Master';
    if (age >= 41) return 'Master 5 (41+)';
    if (age >= 36) return 'Master 4 (36-40)';
    if (age >= 30) return 'Master 1-3 (30-35)';
    return 'Adulto';
  }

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

export function normalizeGender(gender) {
  const raw = (gender || '').toString().trim().toUpperCase();
  if (raw.startsWith('FEM') || raw === 'F') return 'Feminino';
  if (raw.startsWith('MASC') || raw === 'M') return 'Masculino';
  return 'Masculino';
}

export function normalizeBelt(belt) {
  const raw = (belt || '').trim();
  return raw || 'Sem faixa';
}

export function buildDivisionKey(registration, member, referenceDate = new Date()) {
  const modality = normalizeModality(registration.modality);
  const gender = normalizeGender(registration.gender || member?.gender);
  const belt = normalizeBelt(registration.belt);
  const ageGroup = resolveAgeGroup(member?.birth_date ?? member?.birthDate, modality, referenceDate, belt);
  const weightClass = resolveWeightClass(registration.weight, modality, ageGroup);
  return `${modality}|${gender}|${belt}|${weightClass}|${ageGroup}`;
}

export function buildDivisionLabel(divisionKey) {
  const parts = divisionKey.split('|');
  if (parts.length === 5) {
    const [modality, gender, belt, weightClass, ageGroup] = parts;
    return `${modality} · ${gender} · ${belt} · ${weightClass} · ${ageGroup}`;
  }
  const [modality, belt, weightClass, ageGroup] = parts;
  return `${modality} · ${belt} · ${weightClass} · ${ageGroup}`;
}

export function isRegistrationEligible(row) {
  if (!row) return false;
  const status = (row.status || row.reg_status || '').toString().toLowerCase().trim();
  const payStatus = (row.payment_status || row.paymentStatus || '').toString().toLowerCase().trim();
  if (['cancelled', 'canceled', 'cancelado', 'cancelada', 'waitlist'].includes(status)) return false;
  if (
    ['cancelled', 'canceled', 'cancelado', 'cancelada'].includes(payStatus) &&
    !['paid', 'confirmed', 'checked_in'].includes(status)
  ) {
    return false;
  }
  // Permite montar chaves com inscritos confirmados, checked-in ou com pagamento pendente
  return true;
}

export function groupRegistrationsByDivision(registrations, membersByRegId = new Map()) {
  const groups = new Map();
  for (const reg of registrations) {
    if (!isRegistrationEligible(reg)) continue;
    const member = membersByRegId.get(reg.reg_id || reg._id || reg.id) || {
      birth_date: reg.birth_date,
      birthDate: reg.birth_date,
      gender: reg.gender,
    };

    const modalities = extractModalities(reg.modality);
    for (const mod of modalities) {
      const key = buildDivisionKey(
        { modality: mod, belt: reg.belt, weight: reg.weight, gender: reg.gender },
        member
      );
      if (!groups.has(key)) {
        groups.set(key, {
          divisionKey: key,
          divisionLabel: buildDivisionLabel(key),
          registrations: [],
        });
      }
      if (!groups.get(key).registrations.some((r) => r.reg_id === reg.reg_id)) {
        groups.get(key).registrations.push(reg);
      }
    }
  }
  return [...groups.values()].sort((a, b) => a.divisionLabel.localeCompare(b.divisionLabel, 'pt-BR'));
}

export const WEIGHT_CLASS_OPTIONS = ADULT_WEIGHT_CLASSES.map((c) => c.label);
