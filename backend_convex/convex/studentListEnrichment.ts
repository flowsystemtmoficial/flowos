import type { QueryCtx } from "./_generated/server";
import type { Doc, Id } from "./_generated/dataModel";
import { summarizeDailyPackPayments } from "./lib/dailyPack";
import { isCashPendingApproval } from "./lib/cashPaymentApproval";
import { getPaymentDisplayStatus, type PaymentDisplayStatus } from "./lib/paymentDisplayStatus";
import {
  buildMonthlyDueDate,
  getNextReferenceMonth,
  resolveMonthlyDueDay,
} from "./lib/referenceMonth";
import { resolveMemberFk } from "./lib/memberHelpers";
import { resolveMemberAvatarUrl } from "./lib/studentAvatar";

/** Mais recentes primeiro (cadastro). Usa `_creationTime` como desempate. */
export function compareStudentsByNewestFirst(
  a: { createdAt: number; _creationTime: number },
  b: { createdAt: number; _creationTime: number },
) {
  const diff = b.createdAt - a.createdAt;
  if (diff !== 0) return diff;
  return b._creationTime - a._creationTime;
}

/** Prioridade na listagem: atrasado → pendente → pago; depois mais recentes. */
export function getPaymentSortRank(paymentStatus: PaymentDisplayStatus | string): number {
  if (paymentStatus === "late") return 0;
  if (paymentStatus === "pending") return 1;
  return 2;
}

export function compareStudentsByPaymentPriorityThenNewest(
  a: {
    paymentStatus: PaymentDisplayStatus | string;
    createdAt: number;
    _creationTime: number;
  },
  b: {
    paymentStatus: PaymentDisplayStatus | string;
    createdAt: number;
    _creationTime: number;
  },
) {
  const rankDiff = getPaymentSortRank(a.paymentStatus) - getPaymentSortRank(b.paymentStatus);
  if (rankDiff !== 0) return rankDiff;
  return compareStudentsByNewestFirst(a, b);
}

/** Omits heavy fields from list responses. */
function studentListFields(student: Doc<"members">) {
  const { faceDescriptors: _faceDescriptors, notes: _notes, ...rest } = student;
  return rest;
}

async function batchAvatarUrls(
  ctx: QueryCtx,
  students: Doc<"members">[],
): Promise<Map<string, string | undefined>> {
  const avatarByStudentId = new Map<string, string | undefined>();

  await Promise.all(
    students.map(async (student) => {
      const avatarUrl = await resolveMemberAvatarUrl(ctx, student);
      avatarByStudentId.set(student._id, avatarUrl);
    }),
  );

  return avatarByStudentId;
}

export async function enrichStudentsListBatch(
  ctx: QueryCtx,
  students: Doc<"members">[],
  referenceMonth: string,
  options?: { skipAvatars?: boolean },
) {
  if (students.length === 0) return [];

  const ctId = students[0].ctId;

  const monthPayments = await ctx.db
    .query("payments")
    .withIndex("by_ct_reference_month", (q) =>
      q.eq("ctId", ctId).eq("referenceMonth", referenceMonth),
    )
    .collect();
  // Filtra pagamentos sem `studentId` (eventos de guest) — esses não pertencem
  // a nenhum aluno cadastrado e não devem aparecer no enriquecimento.
  const paymentByStudentId = new Map(
    monthPayments
      .filter((p): p is typeof p & { studentId: Id<"members"> } => Boolean(p.studentId))
      .map((p) => [p.studentId, p] as const),
  );

  const planIds = new Set<Id<"plans">>();
  const categoryIds = new Set<Id<"categories">>();
  for (const student of students) {
    if (student.planId) planIds.add(student.planId);
    if (student.categoryId) categoryIds.add(student.categoryId);
  }

  const planMap = new Map<Id<"plans">, Doc<"plans"> | null>();
  const categoryMap = new Map<Id<"categories">, Doc<"categories"> | null>();
  await Promise.all([
    ...[...planIds].map(async (id) => {
      planMap.set(id, await ctx.db.get(id));
    }),
    ...[...categoryIds].map(async (id) => {
      categoryMap.set(id, await ctx.db.get(id));
    }),
  ]);

  const needsEnrollment = students.filter((s) => !s.planId && !s.categoryId);
  const enrollmentByStudentId = new Map<Id<"members">, Doc<"enrollments"> | null>();
  await Promise.all(
    needsEnrollment.map(async (student) => {
      const enrollment = await ctx.db
        .query("enrollments")
        .withIndex("by_student", (q) => q.eq("studentId", student._id))
        .filter((q) => q.eq(q.field("status"), "active"))
        .first();
      enrollmentByStudentId.set(student._id, enrollment);
      if (enrollment) {
        categoryIds.add(enrollment.categoryId);
      }
    }),
  );

  for (const enrollment of enrollmentByStudentId.values()) {
    if (enrollment && !categoryMap.has(enrollment.categoryId)) {
      categoryMap.set(enrollment.categoryId, await ctx.db.get(enrollment.categoryId));
    }
  }

  const avatarByStudentId = options?.skipAvatars
    ? new Map<string, string | undefined>()
    : await batchAvatarUrls(ctx, students);

  const dailyStudentIds = students
    .filter((s) => {
      if (!s.planId) return false;
      const plan = planMap.get(s.planId);
      return plan?.type === "daily";
    })
    .map((s) => s._id);

  const dailyStudentIdSet = new Set(dailyStudentIds);
  const dailyPaymentsByStudentId = new Map<Id<"members">, Doc<"payments">[]>();
  if (dailyStudentIdSet.size > 0) {
    await Promise.all(
      [...dailyStudentIdSet].map(async (studentId) => {
        const [byMember, byStudent] = await Promise.all([
          ctx.db
            .query("payments")
            .withIndex("by_member", (q) => q.eq("memberId", studentId))
            .collect(),
          ctx.db
            .query("payments")
            .withIndex("by_student", (q) => q.eq("studentId", studentId))
            .collect(),
        ]);
        const allPayments = [...byMember, ...byStudent];
        const uniquePayments = Array.from(
          new Map(allPayments.map((p) => [p._id, p])).values(),
        );
        const dailyPayments = uniquePayments.filter((p) => p.type === "daily");
        if (dailyPayments.length > 0) {
          dailyPaymentsByStudentId.set(studentId, dailyPayments);
        }
      }),
    );
  }

  return students.map((student) => {
    let categoryId = student.categoryId;
    let finalAmount = student.finalAmount;
    let dueDay = student.dueDay;
    let planType: "monthly" | "daily" = "monthly";

    if (student.planId) {
      const plan = planMap.get(student.planId);
      if (plan) {
        finalAmount = Math.max(0, plan.amount - (student.discountAmount || 0));
        planType = plan.type || "monthly";
      }
    } else if (!categoryId) {
      const enrollment = enrollmentByStudentId.get(student._id);
      if (enrollment) {
        categoryId = enrollment.categoryId;
        if (finalAmount === 0) {
          const cat = categoryMap.get(enrollment.categoryId);
          if (cat?.monthlyAmount) finalAmount = cat.monthlyAmount;
        }
      }
    } else {
      const cat = categoryMap.get(categoryId);
      if (cat?.monthlyAmount) {
        finalAmount = Math.max(0, cat.monthlyAmount - (student.discountAmount || 0));
      }
    }

    const currentMonthPayment = paymentByStudentId.get(student._id);
    const dailyPayments = dailyPaymentsByStudentId.get(student._id) ?? [];
    const dailySummary = planType === "daily" ? summarizeDailyPackPayments(dailyPayments) : null;
    const latestDailyPayment =
      planType === "daily"
        ? [...dailyPayments]
            .filter((p) => p.type === "daily")
            .sort((a, b) => b.referenceMonth.localeCompare(a.referenceMonth))[0]
        : undefined;

    // Badge/filtro: parceria não usa status de pagamento convencional na listagem.
    let displayPaymentStatus: PaymentDisplayStatus;
    if (student.partnershipApprovalStatus === "pending") {
      displayPaymentStatus = "pending";
    } else if (student.partnershipApprovalStatus === "approved") {
      displayPaymentStatus = "paid";
    } else if (planType === "daily" && dailySummary) {
      displayPaymentStatus = dailySummary.paymentStatus;
    } else if (planType === "monthly") {
      displayPaymentStatus = currentMonthPayment
        ? getPaymentDisplayStatus(currentMonthPayment)
        : (student.paymentStatus ?? "pending");
    } else if (currentMonthPayment) {
      displayPaymentStatus = getPaymentDisplayStatus(currentMonthPayment);
    } else {
      displayPaymentStatus =
        student.paymentStatus === "paid" ||
        student.paymentStatus === "late" ||
        student.paymentStatus === "pending"
          ? student.paymentStatus
          : "pending";
    }

    const displayPayment = planType === "daily" ? latestDailyPayment : currentMonthPayment;

    const monthlyDueDate =
      planType === "monthly"
        ? (currentMonthPayment?.dueDate ?? buildMonthlyDueDate(referenceMonth, dueDay ?? 1))
        : undefined;

    const dueDayForCycle = resolveMonthlyDueDay(
      currentMonthPayment?.dueDate ?? monthlyDueDate,
      dueDay,
    );

    const nextMonthlyDueDate =
      planType === "monthly" &&
      currentMonthPayment?.status === "paid" &&
      !isCashPendingApproval(currentMonthPayment)
        ? buildMonthlyDueDate(getNextReferenceMonth(referenceMonth), dueDayForCycle)
        : undefined;

    return {
      ...studentListFields(student),
      avatarUrl: avatarByStudentId.get(student._id),
      categoryId,
      finalAmount:
        planType === "daily" && dailySummary ? dailySummary.dailyDisplayAmount : finalAmount,
      dueDay,
      monthlyDueDate,
      nextMonthlyDueDate,
      planType,
      dailySessionDates: dailySummary?.dailySessionDates,
      dailyDisplayAmount: dailySummary?.dailyDisplayAmount,
      paymentStatus: displayPaymentStatus,
      currentPaymentMethod: displayPayment?.paymentMethod,
      cashApprovalStatus: displayPayment?.cashApprovalStatus,
      paymentProofStorageId: displayPayment?.paymentProofStorageId,
      partnershipApprovalStatus: student.partnershipApprovalStatus,
    };
  });
}

export async function enrichStudentDetail(
  ctx: QueryCtx,
  student: Doc<"members">,
  referenceMonth: string,
) {
  try {
    console.log(`[enrichStudentDetail] Iniciando enriquecimento do aluno ${student._id} (${student.name}), referenceMonth: ${referenceMonth}`);
    const batchResult = await enrichStudentsListBatch(ctx, [student], referenceMonth);
    console.log(`[enrichStudentDetail] batchResult length: ${batchResult.length}`);
    const enriched = batchResult[0];
    if (!enriched) {
      console.log(`[enrichStudentDetail] Nenhum aluno enriquecido encontrado para ${student._id}`);
      return null;
    }

    let planName: string | undefined;
    if (student.planId) {
      console.log(`[enrichStudentDetail] Buscando plano ${student.planId}`);
      const plan = await ctx.db.get(student.planId);
      planName = plan?.name;
    }

    let categoryName: string | undefined;
    if (enriched.categoryId) {
      console.log(`[enrichStudentDetail] Buscando categoria ${enriched.categoryId}`);
      const category = await ctx.db.get(enriched.categoryId);
      categoryName = category?.name;
    }

    console.log(`[enrichStudentDetail] Aluno ${student._id} enriquecido com sucesso`);
    return {
      ...enriched,
      notes: student.notes,
      planName,
      categoryName,
    };
  } catch (error) {
    console.error(`[enrichStudentDetail] ERRO no enriquecimento do aluno ${student._id}:`, error);
    throw error;
  }
}

export function filterStudentsForList(
  students: Awaited<ReturnType<typeof enrichStudentsListBatch>>,
  filters: {
    search?: string;
    categoryId?: string;
    paymentStatus?: string;
    studentStatus?: string;
    planType?: "monthly" | "daily";
  },
) {
  const search = filters.search?.toLowerCase().trim() ?? "";
  return students.filter((s) => {
    if (filters.planType && s.planType !== filters.planType) {
      return false;
    }
    if (search) {
      const matchSearch =
        s.name.toLowerCase().includes(search) || (s.phone && s.phone.includes(search));
      if (!matchSearch) return false;
    }
    if (filters.categoryId && filters.categoryId !== "Todos") {
      if (s.categoryId !== filters.categoryId) return false;
    }
    if (filters.paymentStatus && filters.paymentStatus !== "Todos") {
      if (filters.paymentStatus === "cash_pending") {
        if (s.cashApprovalStatus !== "pending") return false;
      } else if (filters.paymentStatus === "partnership_pending") {
        if (s.partnershipApprovalStatus !== "pending") return false;
      } else if (s.paymentStatus !== filters.paymentStatus) {
        return false;
      }
    }
    if (filters.studentStatus && filters.studentStatus !== "Todos") {
      if (s.studentStatus !== filters.studentStatus) return false;
    }
    return true;
  });
}
