import { formatCurrency } from "@/lib/utils";

export const HIDDEN_CURRENCY_LABEL = "R$ ••••";

export function displayCurrency(value: number, hideValues: boolean) {
  return hideValues ? HIDDEN_CURRENCY_LABEL : formatCurrency(value);
}

export function displayPercent(value: number, hideValues: boolean) {
  return hideValues ? "••%" : `${Math.round(value)}%`;
}

export function buildReportMonthOptions(count = 12) {
  const options: Array<{ value: string; label: string }> = [];
  const d = new Date();
  for (let i = 0; i < count; i++) {
    const date = new Date(d.getFullYear(), d.getMonth() - i, 1);
    const value = `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}`;
    const label = date.toLocaleDateString("pt-BR", {
      month: "long",
      year: "numeric",
    });
    options.push({
      value,
      label: label.charAt(0).toUpperCase() + label.slice(1),
    });
  }
  return options;
}

export const TYPE_COLORS: Record<string, string> = {
  monthly: "#22c55e",
  daily: "#3b82f6",
  event: "#a855f7",
  store: "#f97316",
  sponsor: "#eab308",
};

export const PAYMENT_TYPE_LABELS: Record<string, string> = {
  monthly: "Mensalidades",
  daily: "Diárias",
  event: "Eventos",
  store: "Loja",
  sponsor: "Patrocinadores",
};

export function getPaymentMethodLabel(method?: string) {
  switch (method) {
    case "pix":
      return "Pix";
    case "credit_card":
      return "Cartão de crédito";
    case "debit_card":
      return "Cartão de débito";
    case "cash":
      return "Dinheiro";
    case "bank_transfer":
      return "Transferência";
    case "stripe":
      return "Stripe";
    case "partnership":
      return "Parceria";
    case "other":
      return "Outro";
    default:
      return "Não informado";
  }
}

export function getStatusLabel(status: string) {
  switch (status) {
    case "paid":
      return "Pago";
    case "pending":
      return "Pendente";
    case "late":
      return "Em atraso";
    case "cancelled":
      return "Cancelado";
    default:
      return status;
  }
}
