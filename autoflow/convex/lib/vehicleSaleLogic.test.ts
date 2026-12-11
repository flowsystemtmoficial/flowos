import { describe, expect, it } from "vitest";
import {
  addMonthsToIsoDate,
  buildDueDateCascadeUpdates,
  deriveInstallmentStatus,
} from "./vehicleSaleLogic";
import type { Doc, Id } from "../_generated/dataModel";

const agencyId = "agency" as Id<"cts">;
const saleId = "sale" as Id<"vehicleSales">;
const vehicleId = "vehicle" as Id<"vehicles">;
const clientId = "client" as Id<"clients">;

function installment(
  id: string,
  installmentNumber: number,
  dueDate: string,
  status: Doc<"vehicleInstallments">["status"] = "pending",
): Doc<"vehicleInstallments"> {
  return {
    _id: id as Id<"vehicleInstallments">,
    _creationTime: 0,
    agencyId,
    saleId,
    vehicleId,
    clientId,
    installmentNumber,
    dueDate,
    expectedAmount: 500,
    paidAmount: 0,
    status,
    createdAt: 0,
    updatedAt: 0,
  };
}

describe("addMonthsToIsoDate", () => {
  it("avança meses preservando o dia quando possível", () => {
    expect(addMonthsToIsoDate("2026-01-15", 1)).toBe("2026-02-15");
    expect(addMonthsToIsoDate("2026-01-31", 1)).toBe("2026-03-03");
  });
});

describe("deriveInstallmentStatus", () => {
  it("marca parcela pendente como atrasada após o vencimento", () => {
    expect(
      deriveInstallmentStatus({ status: "pending", dueDate: "2026-05-01" }, "2026-06-01"),
    ).toBe("late");
  });

  it("mantém parcela paga", () => {
    expect(
      deriveInstallmentStatus({ status: "paid", dueDate: "2026-05-01" }, "2026-06-01"),
    ).toBe("paid");
  });
});

describe("buildDueDateCascadeUpdates", () => {
  it("propaga vencimentos das parcelas seguintes", () => {
    const all = [
      installment("i1", 1, "2026-07-10"),
      installment("i2", 2, "2026-08-10"),
      installment("i3", 3, "2026-09-10"),
    ];

    const { updates, shouldUpdateFirstDueDate } = buildDueDateCascadeUpdates({
      target: all[0]!,
      newDueDate: "2026-07-20",
      allInstallments: all,
      todayIso: "2026-06-01",
    });

    expect(shouldUpdateFirstDueDate).toBe(true);
    expect(updates).toHaveLength(3);
    expect(updates[0]?.dueDate).toBe("2026-07-20");
    expect(updates[1]?.dueDate).toBe("2026-08-20");
    expect(updates[2]?.dueDate).toBe("2026-09-20");
  });

  it("atualiza entrada paga sem alterar status", () => {
    const entrada = installment("e0", 0, "2026-06-20", "paid");

    const { updates, shouldUpdateFirstDueDate } = buildDueDateCascadeUpdates({
      target: entrada,
      newDueDate: "2026-07-01",
      allInstallments: [entrada],
      todayIso: "2026-06-01",
    });

    expect(shouldUpdateFirstDueDate).toBe(false);
    expect(updates).toHaveLength(1);
    expect(updates[0]?.dueDate).toBe("2026-07-01");
    expect(updates[0]?.status).toBe("paid");
  });

  it("atualiza parcela paga e propaga para pendentes seguintes", () => {
    const all = [
      installment("i1", 1, "2026-07-10", "paid"),
      installment("i2", 2, "2026-08-10", "pending"),
      installment("i3", 3, "2026-09-10", "late"),
    ];

    const { updates, shouldUpdateFirstDueDate } = buildDueDateCascadeUpdates({
      target: all[0]!,
      newDueDate: "2026-07-20",
      allInstallments: all,
      todayIso: "2026-06-01",
    });

    expect(shouldUpdateFirstDueDate).toBe(true);
    expect(updates).toHaveLength(3);
    expect(updates[0]?.status).toBe("paid");
    expect(updates[0]?.dueDate).toBe("2026-07-20");
    expect(updates[1]?.dueDate).toBe("2026-08-20");
    expect(updates[2]?.dueDate).toBe("2026-09-20");
  });

  it("rejeita parcela cancelada", () => {
    const cancelled = installment("i1", 1, "2026-07-10", "cancelled");

    expect(() =>
      buildDueDateCascadeUpdates({
        target: cancelled,
        newDueDate: "2026-07-20",
        allInstallments: [cancelled],
        todayIso: "2026-06-01",
      }),
    ).toThrow("Não é possível editar esta parcela.");
  });
});
