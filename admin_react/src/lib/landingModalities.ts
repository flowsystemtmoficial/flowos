export interface LandingModalityItem {
  name: string;
  description: string;
  image?: string;
  icon?: string;
  alt?: string;
}

export interface LandingModalitiesSection {
  title: string;
  subtitle: string;
  items: LandingModalityItem[];
}

/** Registro unificado: turmas + site público */
export interface ModalityRecord {
  name: string;
  description: string;
  image?: string;
  /** Nome ao carregar; usado para detectar rename/remove nas turmas */
  initialName?: string;
}

export const MODALITY_SECTION_SUBTITLE = "Modalidades";

export interface ModalityEditorState {
  sectionTitle: string;
  sectionSubtitle: string;
  items: ModalityRecord[];
}

const ARTS_COUNT_PHRASES: Record<number, string> = {
  0: "Nenhuma arte",
  1: "Uma arte",
  2: "Duas artes",
  3: "Três artes",
  4: "Quatro artes",
  5: "Cinco artes",
  6: "Seis artes",
  7: "Sete artes",
  8: "Oito artes",
  9: "Nove artes",
  10: "Dez artes",
  11: "Onze artes",
  12: "Doze artes",
};

/** Título da seção no site: "{N} artes" + quebra + "Um propósito" */
export function buildModalitySectionTitle(modalityCount: number): string {
  const count = Math.max(0, Math.floor(modalityCount));
  const artsLine = ARTS_COUNT_PHRASES[count] ?? `${count} artes`;
  return `${artsLine}\nUm propósito`;
}

export function applyModalitySectionHeaders(state: ModalityEditorState): ModalityEditorState {
  const count = state.items.filter((i) => i.name.trim()).length;
  return {
    ...state,
    sectionSubtitle: MODALITY_SECTION_SUBTITLE,
    sectionTitle: buildModalitySectionTitle(count),
  };
}

export interface ModalitySyncDiff {
  renames: Array<{ from: string; to: string }>;
  removed: string[];
}

export type CategoryModalitySource = {
  modalities?: string[];
  /** Turma padrão agrega todas as modalidades — não usar na importação automática. */
  isDefaultCatchAll?: boolean;
};

const DEFAULT_ITEMS: LandingModalityItem[] = [
  {
    name: "MMA",
    description:
      "Mistura completa de striking e grappling. Treinos profissionais para amadores e atletas.",
    image: "",
  },
  {
    name: "Jiu-Jitsu",
    description: "Arte suave brasileira. Faixa branca à preta, com mestres certificados pela CBJJ.",
    image: "",
  },
  {
    name: "Muay Thai",
    description: "Arte das oito armas. Técnica tailandesa autêntica, condicionamento e clinch.",
    image: "",
  },
  {
    name: "Boxe",
    description: "A nobre arte. Footwork, defesa e potência sob orientação de ex-competidores.",
    image: "",
  },
];

function normalizeName(name: string): string {
  return name.trim().toLowerCase();
}

function findLandingItem(
  items: LandingModalityItem[],
  name: string,
): LandingModalityItem | undefined {
  const key = normalizeName(name);
  return items.find((i) => normalizeName(i.name) === key);
}

export function withInitialNames(items: ModalityRecord[]): ModalityRecord[] {
  return items.map((item) => ({
    ...item,
    initialName: item.initialName ?? item.name,
  }));
}

/** Chave estável para rotas de detalhe (usa initialName; sem encoding — use modalityDetail). */
export function getModalityRouteKey(item: ModalityRecord): string {
  return item.initialName ?? item.name;
}

/** Índice da modalidade no catálogo a partir da chave da URL. Retorna -1 se não encontrada. */
export function findModalityIndexByRouteKey(items: ModalityRecord[], routeKey: string): number {
  let decoded: string;
  try {
    decoded = decodeURIComponent(routeKey);
  } catch {
    return -1;
  }
  const target = normalizeName(decoded);
  return items.findIndex(
    (item) =>
      normalizeName(item.initialName ?? item.name) === target ||
      normalizeName(item.name) === target,
  );
}

/** Normaliza nome para comparação (exportado para turmas vinculadas). */
export function normalizeModalityName(name: string): string {
  return normalizeName(name);
}

export function collectModalityNamesFromCategories(
  categories: CategoryModalitySource[] | undefined,
): string[] {
  const seen = new Set<string>();
  const result: string[] = [];
  if (!categories) return result;

  for (const cat of categories) {
    if (cat.isDefaultCatchAll) continue;
    for (const mod of cat.modalities ?? []) {
      const trimmed = mod.trim();
      if (!trimmed) continue;
      const key = normalizeName(trimmed);
      if (seen.has(key)) continue;
      seen.add(key);
      result.push(trimmed);
    }
  }

  return result;
}

export function computeModalitySyncDiff(
  initialItems: ModalityRecord[],
  currentItems: ModalityRecord[],
): ModalitySyncDiff {
  const renames: Array<{ from: string; to: string }> = [];
  const removed: string[] = [];

  const currentKeys = new Set(currentItems.map((i) => normalizeName(i.name)).filter(Boolean));

  for (const initial of initialItems) {
    const from = (initial.initialName ?? initial.name).trim();
    if (!from) continue;

    const current = currentItems.find(
      (i) => normalizeName(i.initialName ?? i.name) === normalizeName(from),
    );

    if (!current) {
      const key = normalizeName(from);
      if (!currentKeys.has(key)) {
        removed.push(from);
      }
      continue;
    }

    const to = current.name.trim();
    if (to && from !== to) {
      renames.push({ from, to });
    }
  }

  return { renames, removed };
}

export function parseLandingModalities(
  raw: unknown,
  options?: { withDefaults?: boolean },
): LandingModalitiesSection {
  const withDefaults = options?.withDefaults ?? true;

  if (!raw) {
    return {
      title: "Quatro artes\nUm propósito",
      subtitle: "Modalidades",
      items: withDefaults ? [...DEFAULT_ITEMS] : [],
    };
  }

  if (Array.isArray(raw)) {
    const items = raw.map((item) => ({
      name: item.name ?? "",
      description: item.description ?? "",
      image: item.image,
      icon: item.icon,
      alt: item.alt,
    }));
    return {
      title: "Quatro artes\nUm propósito",
      subtitle: "Modalidades",
      items: items.length > 0 ? items : withDefaults ? [...DEFAULT_ITEMS] : [],
    };
  }

  const obj = raw as {
    title?: string;
    subtitle?: string;
    items?: LandingModalityItem[];
  };

  const items =
    obj.items?.map((item) => ({
      name: item.name ?? "",
      description: item.description ?? "",
      image: item.image,
      icon: item.icon,
      alt: item.alt,
    })) ?? [];

  return {
    title: obj.title ?? "Quatro artes\nUm propósito",
    subtitle: obj.subtitle ?? "Modalidades",
    items: items.length > 0 ? items : withDefaults ? [...DEFAULT_ITEMS] : [],
  };
}

export function buildLandingModalitiesPayload(section: LandingModalitiesSection): {
  title: string;
  subtitle: string;
  items: Array<{
    name: string;
    description: string;
    image?: string;
    icon?: string;
  }>;
} {
  return {
    title: section.title,
    subtitle: section.subtitle,
    items: section.items.map(({ name, description, image, icon }) => ({
      name,
      description,
      ...(image ? { image } : {}),
      ...(icon ? { icon } : {}),
    })),
  };
}

export function hasLandingModalityName(
  items: LandingModalityItem[] | ModalityRecord[],
  name: string,
): boolean {
  return !!findLandingItem(items as LandingModalityItem[], name);
}

function mergeCategoryNamesIntoItems(
  items: ModalityRecord[],
  categoryNames: string[],
): ModalityRecord[] {
  const seen = new Set(items.map((i) => normalizeName(i.name)));
  const merged = [...items];

  for (const name of categoryNames) {
    const key = normalizeName(name);
    if (!key || seen.has(key)) continue;
    seen.add(key);
    merged.push({ name, description: "", image: "" });
  }

  return merged;
}

/** Monta catálogo a partir de operacional + site (turmas só na importação/migração). */
export function buildModalityEditorState(
  operational: string[] | undefined,
  landingRaw: unknown,
): ModalityEditorState {
  const landing = parseLandingModalities(landingRaw, { withDefaults: false });
  const ops = operational ?? [];
  const items: ModalityRecord[] = [];
  const usedLanding = new Set<string>();

  for (const name of ops) {
    const trimmed = name.trim();
    if (!trimmed) continue;
    const match = findLandingItem(landing.items, trimmed);
    if (match) {
      usedLanding.add(normalizeName(match.name));
      items.push({
        name: trimmed,
        description: match.description ?? "",
        image: match.image,
      });
    } else {
      items.push({ name: trimmed, description: "", image: "" });
    }
  }

  for (const landingItem of landing.items) {
    const key = normalizeName(landingItem.name);
    if (!landingItem.name.trim() || usedLanding.has(key)) continue;
    usedLanding.add(key);
    items.push({
      name: landingItem.name.trim(),
      description: landingItem.description ?? "",
      image: landingItem.image,
    });
  }

  return applyModalitySectionHeaders({
    sectionTitle: landing.title,
    sectionSubtitle: landing.subtitle,
    items: withInitialNames(items),
  });
}

export interface MigrationStatus {
  needed: boolean;
  landingItemCount: number;
  operationalCount: number;
  categoryOnlyCount: number;
  message: string;
}

/** Detecta conteúdo no site ou turmas ainda não unificado */
export function detectMigrationNeeded(
  operational: string[] | undefined,
  landingRaw: unknown,
  categories?: CategoryModalitySource[],
): MigrationStatus {
  const landing = parseLandingModalities(landingRaw, { withDefaults: false });
  const ops = operational ?? [];
  const landingCount = landing.items.filter((i) => i.name.trim()).length;
  const opCount = ops.filter((n) => n.trim()).length;
  const categoryNames = collectModalityNamesFromCategories(categories);

  const catalogKeys = new Set([
    ...ops.map((n) => normalizeName(n)).filter(Boolean),
    ...landing.items.map((i) => normalizeName(i.name)).filter(Boolean),
  ]);

  const missingFromCategories = categoryNames.filter((n) => !catalogKeys.has(normalizeName(n)));
  const categoryOnlyCount = missingFromCategories.length;

  if (landingCount === 0 && categoryOnlyCount === 0) {
    return {
      needed: false,
      landingItemCount: 0,
      operationalCount: opCount,
      categoryOnlyCount: 0,
      message: "",
    };
  }

  const landingNames = landing.items.map((i) => normalizeName(i.name)).filter(Boolean);
  const opNames = new Set(ops.map((n) => normalizeName(n)).filter(Boolean));
  const missingInOps = landingNames.filter((n) => !opNames.has(n));

  if (opCount === 0 && (landingCount > 0 || categoryOnlyCount > 0)) {
    const parts: string[] = [];
    if (landingCount > 0) parts.push(`${landingCount} no site`);
    if (categoryOnlyCount > 0) parts.push(`${categoryOnlyCount} nas turmas`);
    return {
      needed: true,
      landingItemCount: landingCount,
      operationalCount: opCount,
      categoryOnlyCount,
      message: `Encontramos modalidades em ${parts.join(" e ")}. Importe para gerenciar tudo nesta tela.`,
    };
  }

  if (missingInOps.length > 0) {
    return {
      needed: true,
      landingItemCount: landingCount,
      operationalCount: opCount,
      categoryOnlyCount,
      message: `${missingInOps.length} modalidade(s) do site ainda não estão na lista. Importe para sincronizar.`,
    };
  }

  if (categoryOnlyCount > 0) {
    return {
      needed: true,
      landingItemCount: landingCount,
      operationalCount: opCount,
      categoryOnlyCount,
      message: `${categoryOnlyCount} modalidade(s) encontrada(s) só nas turmas. Importe para unificar.`,
    };
  }

  return {
    needed: false,
    landingItemCount: landingCount,
    operationalCount: opCount,
    categoryOnlyCount: 0,
    message: "",
  };
}

/** Importa site + operacional + turmas */
export function migrateFromSiteToEditor(
  operational: string[] | undefined,
  landingRaw: unknown,
  categories?: CategoryModalitySource[],
): ModalityEditorState {
  const landing = parseLandingModalities(landingRaw, { withDefaults: false });
  const ops = operational ?? [];
  const items: ModalityRecord[] = [];
  const seen = new Set<string>();

  for (const landingItem of landing.items) {
    const name = landingItem.name.trim();
    if (!name) continue;
    const key = normalizeName(name);
    if (seen.has(key)) continue;
    seen.add(key);
    items.push({
      name,
      description: landingItem.description ?? "",
      image: landingItem.image ?? "",
    });
  }

  for (const opName of ops) {
    const name = opName.trim();
    if (!name) continue;
    const key = normalizeName(name);
    if (seen.has(key)) continue;
    seen.add(key);
    items.push({ name, description: "", image: "" });
  }

  for (const catName of collectModalityNamesFromCategories(categories)) {
    const key = normalizeName(catName);
    if (seen.has(key)) continue;
    seen.add(key);
    items.push({ name: catName, description: "", image: "" });
  }

  return applyModalitySectionHeaders({
    sectionTitle: landing.title,
    sectionSubtitle: landing.subtitle,
    items: withInitialNames(items),
  });
}

export function editorStateToPersistPayload(state: ModalityEditorState): {
  operational: string[];
  landingSection: LandingModalitiesSection;
} {
  const items = state.items
    .map((i) => ({
      name: i.name.trim(),
      description: i.description.trim(),
      image: i.image?.trim() || undefined,
    }))
    .filter((i) => i.name.length > 0);

  const count = items.length;
  return {
    operational: items.map((i) => i.name),
    landingSection: {
      title: buildModalitySectionTitle(count),
      subtitle: MODALITY_SECTION_SUBTITLE,
      items: items.map((i) => ({
        name: i.name,
        description: i.description,
        ...(i.image ? { image: i.image } : {}),
      })),
    },
  };
}
