export const VEHICLE_SALE_STATUS_LABELS = {
  active: "Ativa",
  completed: "Quitada",
  cancelled: "Cancelada",
} as const;

export const INSTALLMENT_STATUS_LABELS = {
  pending: "Pendente",
  paid: "Pago",
  late: "Atrasado",
  cancelled: "Cancelado",
} as const;

export const PAYMENT_METHOD_LABELS = {
  pix: "PIX",
  credit_card: "Cartão de crédito",
  debit_card: "Cartão de débito",
  cash: "Dinheiro",
  bank_transfer: "Transferência",
  stripe: "Stripe",
  other: "Outro",
} as const;

export type InstallmentStatus = keyof typeof INSTALLMENT_STATUS_LABELS;
export type PaymentMethod = keyof typeof PAYMENT_METHOD_LABELS;

export function installmentStatusBadgeVariant(
  status: InstallmentStatus,
): "default" | "secondary" | "destructive" | "outline" {
  switch (status) {
    case "paid":
      return "default";
    case "late":
      return "destructive";
    case "cancelled":
      return "outline";
    default:
      return "secondary";
  }
}

export function formatInstallmentLabel(number: number): string {
  return number === 0 ? "Entrada" : `${number}ª parcela`;
}

export function todayIso(): string {
  return new Date().toISOString().slice(0, 10);
}

export function currentMonthIso(): string {
  return new Date().toISOString().slice(0, 7);
}

export function addMonthsToIsoDate(isoDate: string, months: number): string {
  const [year, month, day] = isoDate.split("-").map(Number);
  const date = new Date(year, month - 1 + months, day);
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, "0");
  const d = String(date.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

export function computeEqualInstallmentAmounts(
  remaining: number,
  count: number,
): number[] {
  if (count <= 0 || remaining <= 0) {
    return [];
  }

  const baseAmount = Math.floor((remaining / count) * 100) / 100;
  let distributed = 0;
  const amounts: number[] = [];

  for (let i = 1; i <= count; i++) {
    const isLast = i === count;
    const expectedAmount = isLast
      ? Math.round((remaining - distributed) * 100) / 100
      : baseAmount;
    distributed += expectedAmount;
    amounts.push(expectedAmount);
  }

  return amounts;
}

export function formatDueDateBr(iso: string): string {
  const [y, m, d] = iso.split("-").map(Number);
  const day = String(d).padStart(2, "0");
  const month = String(m).padStart(2, "0");
  return `${day}/${month}/${y}`;
}

export function installmentAmountsMatchRemaining(
  amounts: number[],
  remaining: number,
): boolean {
  const sum = amounts.reduce((acc, amount) => acc + amount, 0);
  return Math.abs(sum - remaining) <= 0.01;
}
