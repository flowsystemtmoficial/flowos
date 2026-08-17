/**
 * Mesma regra de exibição usada em src/pages/Categorias.tsx ao salvar turma.
 */
export function rebuildCategoryDisplayName(args: {
  modalities: string[];
  targetAudience?: string[];
  gender?: string[];
}): string {
  const modalities = args.modalities.filter((m) => m.trim().length > 0);
  const selectedTargets = args.targetAudience ?? [];
  const selectedGenders = args.gender ?? [];

  const modalitiesStr = modalities.join(" + ");
  const targetStr = selectedTargets.join(" / ");
  const genderStr = selectedGenders.join(" / ");

  let finalName = modalitiesStr;
  if (
    selectedTargets.some((t) => t.toLowerCase() === "misto") &&
    selectedGenders.some((g) => g.toLowerCase() === "misto")
  ) {
    finalName += " Misto";
  } else {
    if (targetStr) finalName += ` ${targetStr}`;
    if (genderStr) finalName += ` ${genderStr}`;
  }

  return finalName.trim();
}

function normalizeModalityName(name: string): string {
  return name.trim().toLowerCase();
}

export function applyModalityRenamesAndRemovals(
  modalities: string[] | undefined,
  renames: Array<{ from: string; to: string }>,
  removed: string[],
): string[] {
  const removedSet = new Set(removed.map(normalizeModalityName));
  const renameMap = new Map<string, string>();
  for (const { from, to } of renames) {
    const key = normalizeModalityName(from);
    if (key && to.trim()) {
      renameMap.set(key, to.trim());
    }
  }

  const result: string[] = [];
  for (const mod of modalities ?? []) {
    const trimmed = mod.trim();
    if (!trimmed) continue;
    const key = normalizeModalityName(trimmed);
    if (removedSet.has(key)) continue;

    const renamed = renameMap.get(key);
    result.push(renamed ?? trimmed);
  }

  return result;
}

export function modalitiesArraysEqual(a: string[], b: string[]): boolean {
  if (a.length !== b.length) return false;
  return a.every((val, i) => val === b[i]);
}
