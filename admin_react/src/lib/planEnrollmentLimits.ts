export type EnrollmentPlanLimits = {
  maxModalities?: number;
  maxCategories?: number;
  allowsDefaultCatchAll?: boolean;
};

export type CategoryWithModalities = {
  _id: string;
  modalities?: string[];
  isDefaultCatchAll?: boolean;
};

function isCatchAll(cat: CategoryWithModalities): boolean {
  return cat.isDefaultCatchAll === true;
}

export function collectModalitiesFromCategories(
  categories: CategoryWithModalities[],
  categoryIds: string[],
): string[] {
  const set = new Set<string>();
  for (const id of categoryIds) {
    const cat = categories.find((c) => c._id === id);
    if (!cat) continue;
    for (const m of cat.modalities ?? []) {
      if (m.trim()) set.add(m.trim());
    }
  }
  return Array.from(set);
}

export function categoryMatchesModality(cat: CategoryWithModalities, modality: string): boolean {
  return (cat.modalities ?? []).includes(modality);
}

export function canSelectCategory(
  plan: EnrollmentPlanLimits | null | undefined,
  category: CategoryWithModalities,
  selectedIds: string[],
  lockedModality: string | null,
  allCategories: CategoryWithModalities[],
): { allowed: boolean; reason?: string } {
  if (selectedIds.includes(category._id)) {
    return { allowed: true };
  }

  const selectedCats = selectedIds
    .map((id) => allCategories.find((c) => c._id === id))
    .filter((c): c is CategoryWithModalities => !!c);

  const selectingCatchAll = isCatchAll(category);
  const hasCatchAllSelected = selectedCats.some(isCatchAll);
  const hasRegularSelected = selectedCats.some((c) => !isCatchAll(c));

  if (selectingCatchAll && plan?.allowsDefaultCatchAll !== true) {
    return {
      allowed: false,
      reason: "Este plano não inclui a turma padrão.",
    };
  }
  if (selectingCatchAll && hasRegularSelected) {
    return {
      allowed: false,
      reason: "Turma padrão não pode ser combinada com outras turmas.",
    };
  }
  if (!selectingCatchAll && hasCatchAllSelected) {
    return {
      allowed: false,
      reason: "Remova a turma padrão antes de escolher outras turmas.",
    };
  }

  if (selectingCatchAll || hasCatchAllSelected) {
    return { allowed: true };
  }

  if (plan?.maxCategories != null && plan.maxCategories > 0) {
    if (selectedIds.length >= plan.maxCategories) {
      return {
        allowed: false,
        reason: `Este plano permite no máximo ${plan.maxCategories} turma${plan.maxCategories !== 1 ? "s" : ""}.`,
      };
    }
  }

  if (plan?.maxModalities === 1) {
    if (lockedModality) {
      if (!categoryMatchesModality(category, lockedModality)) {
        return {
          allowed: false,
          reason: "Este plano permite apenas uma modalidade.",
        };
      }
    } else if (selectedIds.length > 0) {
      const modalities = collectModalitiesFromCategories(allCategories, [
        ...selectedIds,
        category._id,
      ]);
      if (modalities.length > 1) {
        return {
          allowed: false,
          reason: "Este plano permite apenas uma modalidade.",
        };
      }
    }
  }

  return { allowed: true };
}

export function isClassStepComplete(
  plan: EnrollmentPlanLimits | null | undefined,
  categoryIds: string[],
  modalityFilter: string,
  allCategories: CategoryWithModalities[] = [],
): boolean {
  if (categoryIds.length === 0) return false;

  const onlyCatchAll =
    categoryIds.length > 0 &&
    categoryIds.every((id) => {
      const cat = allCategories.find((c) => c._id === id);
      return cat && isCatchAll(cat);
    });
  if (onlyCatchAll) return true;

  if (plan?.maxModalities === 1 && modalityFilter === "all") return false;
  return true;
}
