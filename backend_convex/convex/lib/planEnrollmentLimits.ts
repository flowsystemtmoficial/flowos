import { internal } from "../_generated/api";
import type { Doc, Id } from "../_generated/dataModel";
import type { MutationCtx } from "../_generated/server";

type CategoryDoc = Pick<
  Doc<"categories">,
  "_id" | "ctId" | "active" | "modalities" | "maxStudents" | "isDefaultCatchAll"
>;

function isCatchAll(cat: Pick<Doc<"categories">, "isDefaultCatchAll">): boolean {
  return cat.isDefaultCatchAll === true;
}

type PlanLimits = Pick<Doc<"plans">, "maxModalities" | "maxCategories" | "allowsDefaultCatchAll">;

/** Coleta modalidades únicas das turmas (tags em `category.modalities`). */
export function collectModalitiesFromCategories(categories: CategoryDoc[]): string[] {
  const set = new Set<string>();
  for (const cat of categories) {
    for (const m of cat.modalities ?? []) {
      if (m.trim()) set.add(m.trim());
    }
  }
  return Array.from(set);
}

export function assertRegistrationCategoriesAllowed(
  plan: PlanLimits,
  categories: CategoryDoc[],
  ctId: Id<"cts">,
): void {
  if (categories.length === 0) {
    throw new Error("Selecione pelo menos uma turma.");
  }

  const uniqueIds = new Set(categories.map((c) => c._id));
  if (uniqueIds.size !== categories.length) {
    throw new Error("Turmas duplicadas na seleção.");
  }

  for (const category of categories) {
    if (!category.active) {
      throw new Error("Uma das turmas selecionadas está indisponível.");
    }
    if (category.ctId !== ctId) {
      throw new Error("Turma inválida para esta academia.");
    }
  }

  const hasCatchAll = categories.some(isCatchAll);
  const hasRegular = categories.some((c) => !isCatchAll(c));
  if (hasCatchAll && plan.allowsDefaultCatchAll !== true) {
    throw new Error("Este plano não permite a turma padrão.");
  }
  if (hasCatchAll && hasRegular) {
    throw new Error("Turma padrão não pode ser combinada com outras turmas.");
  }

  const onlyCatchAll = hasCatchAll && !hasRegular;

  if (
    !onlyCatchAll &&
    plan.maxCategories !== undefined &&
    plan.maxCategories > 0 &&
    categories.length > plan.maxCategories
  ) {
    throw new Error(
      `Este plano permite no máximo ${plan.maxCategories} turma${plan.maxCategories !== 1 ? "s" : ""}.`,
    );
  }

  if (onlyCatchAll) {
    return;
  }

  const modalities = collectModalitiesFromCategories(categories);
  if (plan.maxModalities === 1) {
    if (modalities.length === 0) {
      throw new Error("Selecione turmas com modalidade definida para este plano.");
    }
    if (modalities.length > 1) {
      throw new Error(
        "Este plano permite apenas uma modalidade. Escolha turmas da mesma modalidade.",
      );
    }
  } else if (
    plan.maxModalities !== undefined &&
    plan.maxModalities > 0 &&
    modalities.length > plan.maxModalities
  ) {
    throw new Error(
      `Este plano permite no máximo ${plan.maxModalities} modalidade${plan.maxModalities !== 1 ? "s" : ""}.`,
    );
  }
}

async function assertCategoryHasCapacity(ctx: MutationCtx, category: CategoryDoc): Promise<void> {
  if (!category.maxStudents) return;

  const enrollments = await ctx.db
    .query("enrollments")
    .withIndex("by_category_status", (q) =>
      q.eq("categoryId", category._id).eq("status", "active"),
    )
    .collect();

  if (enrollments.length >= category.maxStudents) {
    throw new Error("Uma das turmas selecionadas já atingiu o limite máximo de alunos.");
  }
}

type RegistrationEnrollmentNotifyOptions = {
  source: "invite" | "domain";
  approvalType?: "cash" | "pending";
};

/** Cria matrículas ativas para cada turma escolhida no cadastro público. */
export async function createRegistrationEnrollments(
  ctx: MutationCtx,
  studentId: Id<"members">,
  ctId: Id<"cts">,
  categories: CategoryDoc[],
  options?: RegistrationEnrollmentNotifyOptions,
): Promise<void> {
  const now = Date.now();
  for (const category of categories) {
    await assertCategoryHasCapacity(ctx, category);

    const existing = await ctx.db
      .query("enrollments")
      .withIndex("by_student_category", (q) =>
        q.eq("studentId", studentId).eq("categoryId", category._id),
      )
      .filter((q) => q.eq(q.field("status"), "active"))
      .unique();

    if (existing) continue;

    await ctx.db.insert("enrollments", {
      studentId,
      categoryId: category._id,
      ctId,
      status: "active",
      createdAt: now,
    });

    await onEnrollmentActivated(ctx, category._id);

    if (options) {
      await ctx.scheduler.runAfter(0, internal.notifications.notifyInstructorOfClassEnrollment, {
        ctId,
        categoryId: category._id,
        studentId,
        source: options.source,
        approvalType: options.approvalType,
      });
    }
  }
}

import type { StaticPixFields } from "./staticPix";
import { hasAnyPixConfig, hasDynamicPixConfig, trimStaticPixFields } from "./staticPix";
import { onEnrollmentActivated } from "./enrollmentCounts";

function mapPlanPixFields(plan: Doc<"plans">, ctPix?: StaticPixFields) {
  const planFields = trimStaticPixFields(plan);
  const ctFields = trimStaticPixFields(ctPix ?? {});
  const copia = planFields.pixCopiaECola ?? ctFields.pixCopiaECola;
  if (!copia) return {};
  return {
    pixCopiaECola: copia,
    pixKey: planFields.pixKey ?? ctFields.pixKey,
    pixRecipientName: planFields.pixRecipientName ?? ctFields.pixRecipientName,
    pixRecipientCpf: planFields.pixRecipientCpf ?? ctFields.pixRecipientCpf,
    pixBank: planFields.pixBank ?? ctFields.pixBank,
    pixIdentifier: planFields.pixIdentifier ?? ctFields.pixIdentifier,
  };
}

export function mapPlanForPublicEnrollment(plan: Doc<"plans">, ctPix?: StaticPixFields) {
  return {
    _id: plan._id,
    name: plan.name,
    description: plan.description,
    amount: plan.amount,
    type: plan.type,
    maxModalities: plan.maxModalities,
    maxCategories: plan.maxCategories,
    allowsDefaultCatchAll: plan.allowsDefaultCatchAll === true,
    hasPixConfigured: hasAnyPixConfig(plan, ctPix),
    isDynamicPix: hasDynamicPixConfig(ctPix),
    ...mapPlanPixFields(plan, ctPix),
  };
}
