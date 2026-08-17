import {
  getPaymentMethodLabel,
  getStatusLabel,
  PAYMENT_TYPE_LABELS,
} from "@/lib/financialReportDisplay";

export type FinancialReportExportRow = {
  paidAt?: string;
  originLabel: string;
  type: string;
  paymentMethod?: string;
  paidAmount: number;
  status: string;
  referenceMonth: string;
};

function escapeCsvCell(value: string) {
  if (/[",\n\r]/.test(value)) {
    return `"${value.replace(/"/g, '""')}"`;
  }
  return value;
}

function formatCsvDate(paidAt?: string) {
  if (!paidAt) return "";
  const date = new Date(paidAt);
  if (Number.isNaN(date.getTime())) return paidAt;
  return date.toLocaleString("pt-BR", {
    dateStyle: "short",
    timeStyle: "short",
  });
}

function formatMoney(amount: number) {
  return amount.toFixed(2).replace(".", ",");
}

export function buildFinancialReportCsv(rows: FinancialReportExportRow[], referenceMonth: string) {
  const header = [
    "Data pagamento",
    "Origem",
    "Tipo",
    "Forma de pagamento",
    "Valor",
    "Status",
    "Mês referência",
  ];

  const lines = [
    header.join(";"),
    ...rows.map((row) =>
      [
        formatCsvDate(row.paidAt),
        row.originLabel,
        PAYMENT_TYPE_LABELS[row.type] ?? row.type,
        getPaymentMethodLabel(row.paymentMethod),
        formatMoney(row.paidAmount),
        getStatusLabel(row.status),
        row.referenceMonth,
      ]
        .map((cell) => escapeCsvCell(String(cell)))
        .join(";"),
    ),
  ];

  const bom = "\uFEFF";
  return bom + lines.join("\r\n") + `\r\n# Relatório Fight Flow — ${referenceMonth}\r\n`;
}

export function downloadFinancialReportCsv(
  rows: FinancialReportExportRow[],
  referenceMonth: string,
) {
  const content = buildFinancialReportCsv(rows, referenceMonth);
  const blob = new Blob([content], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = `relatorio-financeiro-${referenceMonth}.csv`;
  document.body.appendChild(anchor);
  anchor.click();
  anchor.remove();
  setTimeout(() => URL.revokeObjectURL(url), 0);
}
