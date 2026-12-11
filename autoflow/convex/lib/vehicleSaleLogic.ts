import type { Doc, Id } from "../_generated/dataModel";
import type { MutationCtx } from "../_generated/server";
import {
  isValidCalendarDateString,
  normalizeCalendarDateIso,
} from "./calendarDate";

export type InstallmentDraft = {
  installmentNumber: number;
  dueDate: string;
  expectedAmount: number;
};

export function addMonthsToIsoDate(isoDate: string, months: number): string {
  const [year, month, day] = isoDate.split("-").map(Number);
  const date = new Date(year, month - 1 + months, day);
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, "0");
  const d = String(date.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

export function buildInstallmentDrafts(args: {
  totalAmount: number;
  downPayment: number;
  installmentCount: number;
  firstDueDate: string;
  saleDate: number;
  installmentAmounts?: number[];
}): InstallmentDraft[] {
  const downPayment = args.downPayment ?? 0;
  if (downPayment < 0) {
    throw new Error("Entrada não pode ser negativa");
  }
  if (downPayment > args.totalAmount) {
    throw new Error("Entrada não pode ser maior que o valor total");
  }
  if (args.installmentCount < 0) {
    throw new Error("Número de parcelas inválido");
  }

  const remaining = args.totalAmount - downPayment;
  const drafts: InstallmentDraft[] = [];

  if (downPayment > 0) {
    const saleIso = new Date(args.saleDate).toISOString().slice(0, 10);
    drafts.push({
      installmentNumber: 0,
      dueDate: saleIso,
      expectedAmount: downPayment,
    });
  }

  if (args.installmentCount === 0) {
    return drafts;
  }

  if (args.installmentAmounts) {
    if (args.installmentAmounts.length !== args.installmentCount) {
      throw new Error("Quantidade de valores de parcela não confere.");
    }
    for (const amount of args.installmentAmounts) {
      if (amount <= 0) {
        throw new Error("Cada parcela deve ter valor maior que zero.");
      }
    }
    const sum = args.installmentAmounts.reduce((acc, amount) => acc + amount, 0);
    if (Math.abs(sum - remaining) > 0.01) {
      throw new Error("A soma das parcelas deve ser igual ao saldo restante.");
    }

    for (let i = 1; i <= args.installmentCount; i++) {
      drafts.push({
        installmentNumber: i,
        dueDate: addMonthsToIsoDate(args.firstDueDate, i - 1),
        expectedAmount: args.installmentAmounts[i - 1]!,
      });
    }

    return drafts;
  }

  const baseAmount = Math.floor((remaining / args.installmentCount) * 100) / 100;
  let distributed = 0;

  for (let i = 1; i <= args.installmentCount; i++) {
    const isLast = i === args.installmentCount;
    const expectedAmount = isLast
      ? Math.round((remaining - distributed) * 100) / 100
      : baseAmount;
    distributed += expectedAmount;

    drafts.push({
      installmentNumber: i,
      dueDate: addMonthsToIsoDate(args.firstDueDate, i - 1),
      expectedAmount,
    });
  }

  return drafts;
}

export type DueDateCascadeUpdate = {
  installmentId: Id<"vehicleInstallments">;
  dueDate: string;
  status: Doc<"vehicleInstallments">["status"];
};

export function buildDueDateCascadeUpdates(args: {
  target: Doc<"vehicleInstallments">;
  newDueDate: string;
  allInstallments: Doc<"vehicleInstallments">[];
  todayIso: string;
}): { updates: DueDateCascadeUpdate[]; shouldUpdateFirstDueDate: boolean } {
  const { target, allInstallments, todayIso } = args;
  const dueDate = normalizeCalendarDateIso(args.newDueDate);

  if (!isValidCalendarDateString(dueDate)) {
    throw new Error("Data de vencimento inválida.");
  }
  if (target.status === "cancelled") {
    throw new Error("Não é possível editar esta parcela.");
  }

  if (target.installmentNumber === 0) {
    return {
      updates: [
        {
          installmentId: target._id,
          dueDate,
          status: target.status,
        },
      ],
      shouldUpdateFirstDueDate: false,
    };
  }

  const anchorNumber = target.installmentNumber;
  const updates: DueDateCascadeUpdate[] = [];
  const targetIsPaid = target.status === "paid";

  if (targetIsPaid) {
    updates.push({
      installmentId: target._id,
      dueDate,
      status: "paid",
    });
  }

  for (const installment of allInstallments) {
    if (installment.installmentNumber < anchorNumber) continue;
    if (installment.status === "paid" || installment.status === "cancelled") continue;

    const monthOffset = installment.installmentNumber - anchorNumber;
    const computedDueDate = addMonthsToIsoDate(dueDate, monthOffset);
    const baseStatus =
      installment.status === "late" ? ("late" as const) : ("pending" as const);

    updates.push({
      installmentId: installment._id,
      dueDate: computedDueDate,
      status: deriveInstallmentStatus(
        { status: baseStatus, dueDate: computedDueDate },
        todayIso,
      ),
    });
  }

  if (updates.length === 0) {
    throw new Error("Nenhuma parcela elegível para atualização.");
  }

  return {
    updates,
    shouldUpdateFirstDueDate: anchorNumber === 1,
  };
}

export function deriveInstallmentStatus(
  installment: Pick<Doc<"vehicleInstallments">, "status" | "dueDate">,
  todayIso: string,
): Doc<"vehicleInstallments">["status"] {
  if (installment.status === "paid" || installment.status === "cancelled") {
    return installment.status;
  }
  if (installment.dueDate < todayIso) {
    return "late";
  }
  return installment.status === "late" ? "pending" : installment.status;
}

export function computeSaleSummary(
  installments: Array<Pick<Doc<"vehicleInstallments">, "expectedAmount" | "paidAmount" | "status">>,
) {
  const active = installments.filter((i) => i.status !== "cancelled");
  const totalExpected = active.reduce((sum, i) => sum + i.expectedAmount, 0);
  const totalPaid = active.reduce(
    (sum, i) => sum + (i.status === "paid" ? i.paidAmount : 0),
    0,
  );
  const pendingCount = active.filter(
    (i) => i.status === "pending" || i.status === "late",
  ).length;
  const overdueCount = active.filter((i) => i.status === "late").length;

  return {
    totalExpected,
    totalPaid,
    balance: Math.round((totalExpected - totalPaid) * 100) / 100,
    pendingCount,
    overdueCount,
    progressPercent:
      totalExpected > 0 ? Math.round((totalPaid / totalExpected) * 100) : 0,
  };
}

export async function insertInstallments(
  ctx: MutationCtx,
  args: {
    saleId: Id<"vehicleSales">;
    agencyId: Id<"cts">;
    vehicleId: Id<"vehicles">;
    clientId: Id<"clients">;
    drafts: InstallmentDraft[];
    now: number;
  },
) {
  for (const draft of args.drafts) {
    await ctx.db.insert("vehicleInstallments", {
      saleId: args.saleId,
      agencyId: args.agencyId,
      vehicleId: args.vehicleId,
      clientId: args.clientId,
      installmentNumber: draft.installmentNumber,
      dueDate: draft.dueDate,
      expectedAmount: draft.expectedAmount,
      paidAmount: 0,
      status: "pending",
      createdAt: args.now,
      updatedAt: args.now,
    });
  }
}

export async function getActiveSaleForVehicle(
  ctx: { db: MutationCtx["db"] },
  vehicleId: Id<"vehicles">,
) {
  const sales = await ctx.db
    .query("vehicleSales")
    .withIndex("by_vehicle", (q) => q.eq("vehicleId", vehicleId))
    .collect();

  return sales.find((s) => s.status === "active") ?? null;
}

export async function syncSaleDateForVehicle(
  ctx: MutationCtx,
  vehicleId: Id<"vehicles">,
  saleDate: number,
  now: number,
) {
  const sale = await getActiveSaleForVehicle(ctx, vehicleId);
  if (!sale || sale.saleDate === saleDate) return;

  await ctx.db.patch(sale._id, { saleDate, updatedAt: now });

  const installments = await ctx.db
    .query("vehicleInstallments")
    .withIndex("by_sale", (q) => q.eq("saleId", sale._id))
    .collect();

  const entrada = installments.find((i) => i.installmentNumber === 0);
  if (entrada && entrada.status !== "paid" && entrada.status !== "cancelled") {
    const dueDate = new Date(saleDate).toISOString().slice(0, 10);
    const today = new Date().toISOString().slice(0, 10);
    await ctx.db.patch(entrada._id, {
      dueDate,
      status: deriveInstallmentStatus({ ...entrada, dueDate }, today),
      updatedAt: now,
    });
  }
}

export async function refreshSaleCompletion(
  ctx: MutationCtx,
  saleId: Id<"vehicleSales">,
  now: number,
) {
  const installments = await ctx.db
    .query("vehicleInstallments")
    .withIndex("by_sale", (q) => q.eq("saleId", saleId))
    .collect();

  const active = installments.filter((i) => i.status !== "cancelled");
  const hasUnpaid = active.some(
    (i) => i.status === "pending" || i.status === "late",
  );
  const allPaid =
    active.length > 0 &&
    active.every((i) => i.status === "paid") &&
    active.some((i) => i.status === "paid");

  if (allPaid) {
    await ctx.db.patch(saleId, { status: "completed", updatedAt: now });
  } else if (hasUnpaid) {
    const sale = await ctx.db.get(saleId);
    if (sale && sale.status !== "active") {
      await ctx.db.patch(saleId, { status: "active", updatedAt: now });
    }
  }
}

function formatInstallmentLabel(number: number): string {
  return number === 0 ? "Entrada" : `${number}ª parcela`;
}

function findInstallmentForNumber(
  installments: Doc<"vehicleInstallments">[],
  installmentNumber: number,
): Doc<"vehicleInstallments"> | undefined {
  const active = installments.find(
    (i) => i.installmentNumber === installmentNumber && i.status !== "cancelled",
  );
  if (active) return active;
  return installments.find(
    (i) => i.installmentNumber === installmentNumber && i.status === "cancelled",
  );
}

export async function reconcileSaleInstallments(
  ctx: MutationCtx,
  args: {
    sale: Doc<"vehicleSales">;
    installments: Doc<"vehicleInstallments">[];
    drafts: InstallmentDraft[];
    totalAmount: number;
    now: number;
    todayIso: string;
  },
) {
  const { sale, installments, drafts, totalAmount, now, todayIso } = args;

  const draftSum = drafts.reduce((sum, d) => sum + d.expectedAmount, 0);
  if (Math.abs(draftSum - totalAmount) > 0.01) {
    throw new Error("A soma das parcelas deve ser igual ao valor total da venda.");
  }

  const paidInstallments = installments.filter((i) => i.status === "paid");
  const totalPaid = paidInstallments.reduce((sum, i) => sum + i.paidAmount, 0);
  if (totalAmount < totalPaid - 0.01) {
    throw new Error("O valor total não pode ser menor que o valor já pago.");
  }

  for (const paid of paidInstallments) {
    const draft = drafts.find((d) => d.installmentNumber === paid.installmentNumber);
    if (!draft) {
      throw new Error(
        `${formatInstallmentLabel(paid.installmentNumber)} já foi paga e não pode ser removida.`,
      );
    }
    if (Math.abs(draft.expectedAmount - paid.expectedAmount) > 0.01) {
      throw new Error(
        `${formatInstallmentLabel(paid.installmentNumber)} já foi paga e não pode ser alterada.`,
      );
    }
    if (draft.dueDate !== paid.dueDate) {
      throw new Error(
        `${formatInstallmentLabel(paid.installmentNumber)} já foi paga e não pode ter o vencimento alterado.`,
      );
    }
  }

  const draftNumbers = new Set(drafts.map((d) => d.installmentNumber));

  for (const draft of drafts) {
    const existing = findInstallmentForNumber(installments, draft.installmentNumber);

    if (existing?.status === "paid") {
      continue;
    }

    if (existing) {
      const status = deriveInstallmentStatus(
        { status: existing.status === "cancelled" ? "pending" : existing.status, dueDate: draft.dueDate },
        todayIso,
      );
      await ctx.db.patch(existing._id, {
        expectedAmount: draft.expectedAmount,
        dueDate: draft.dueDate,
        status,
        updatedAt: now,
      });
      continue;
    }

    await ctx.db.insert("vehicleInstallments", {
      saleId: sale._id,
      agencyId: sale.agencyId,
      vehicleId: sale.vehicleId,
      clientId: sale.clientId,
      installmentNumber: draft.installmentNumber,
      dueDate: draft.dueDate,
      expectedAmount: draft.expectedAmount,
      paidAmount: 0,
      status: deriveInstallmentStatus({ status: "pending", dueDate: draft.dueDate }, todayIso),
      createdAt: now,
      updatedAt: now,
    });
  }

  for (const installment of installments) {
    if (installment.status === "paid" || installment.status === "cancelled") {
      continue;
    }
    if (!draftNumbers.has(installment.installmentNumber)) {
      await ctx.db.patch(installment._id, {
        status: "cancelled",
        updatedAt: now,
      });
    }
  }
}
