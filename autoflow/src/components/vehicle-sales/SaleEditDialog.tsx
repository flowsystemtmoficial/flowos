import { useEffect, useMemo, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { useTodayIso } from "@/hooks/use-today-iso";
import {
  Dialog,
  DialogContent,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  formatBrlCurrencyFromNumber,
  formatBrlCurrencyInput,
  parseBrlCurrencyInput,
} from "@/lib/currencyInput";
import {
  addMonthsToIsoDate,
  formatDueDateBr,
  formatInstallmentLabel,
  installmentAmountsMatchRemaining,
} from "@/lib/vehicleSales";
import { cn } from "@/lib/utils";

type SaleSummary = {
  totalExpected: number;
  totalPaid: number;
  balance: number;
  pendingCount: number;
  overdueCount: number;
  progressPercent: number;
};

type UnpaidRow = {
  installmentNumber: number;
  amount: string;
  dueDate: string;
};

type SaleEditDialogProps = {
  sale: Doc<"vehicleSales"> & { summary: SaleSummary };
  installments: Doc<"vehicleInstallments">[];
  open: boolean;
  onOpenChange: (open: boolean) => void;
};

function getPaidInstallments(installments: Doc<"vehicleInstallments">[]) {
  return installments
    .filter((i) => i.status === "paid")
    .sort((a, b) => a.installmentNumber - b.installmentNumber);
}

function getUnpaidInstallments(installments: Doc<"vehicleInstallments">[]) {
  return installments
    .filter((i) => i.status !== "paid" && i.status !== "cancelled")
    .sort((a, b) => a.installmentNumber - b.installmentNumber);
}

function buildUnpaidRows(
  unpaid: Doc<"vehicleInstallments">[],
  count: number,
  firstDueDate: string,
  paidInstallments: Doc<"vehicleInstallments">[],
): UnpaidRow[] {
  const maxNumber = Math.max(
    0,
    ...paidInstallments.map((i) => i.installmentNumber),
    ...unpaid.map((i) => i.installmentNumber),
  );

  const rows: UnpaidRow[] = [];
  for (let index = 0; index < count; index++) {
    const existing = unpaid[index];
    rows.push({
      installmentNumber:
        existing?.installmentNumber ?? maxNumber + (index - unpaid.length) + 1,
      amount: existing
        ? formatBrlCurrencyFromNumber(existing.expectedAmount)
        : "",
      dueDate:
        existing?.dueDate ??
        (firstDueDate ? addMonthsToIsoDate(firstDueDate, index) : ""),
    });
  }
  return rows;
}

export function SaleEditDialog({
  sale,
  installments,
  open,
  onOpenChange,
}: SaleEditDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const today = useTodayIso();
  const updateTerms = useMutation(api.vehicleSales.updateTerms);

  const paidInstallments = useMemo(
    () => getPaidInstallments(installments),
    [installments],
  );
  const paidRegularTotal = useMemo(
    () =>
      paidInstallments
        .filter((i) => i.installmentNumber > 0)
        .reduce((sum, i) => sum + i.expectedAmount, 0),
    [paidInstallments],
  );
  const entradaPaid = useMemo(
    () => paidInstallments.some((i) => i.installmentNumber === 0),
    [paidInstallments],
  );

  const [totalAmount, setTotalAmount] = useState("");
  const [downPayment, setDownPayment] = useState("");
  const [installmentCount, setInstallmentCount] = useState("0");
  const [firstDueDate, setFirstDueDate] = useState("");
  const [unpaidRows, setUnpaidRows] = useState<UnpaidRow[]>([]);
  const [saving, setSaving] = useState(false);
  const [initialized, setInitialized] = useState(false);

  useEffect(() => {
    if (!open) {
      setInitialized(false);
      return;
    }
    if (initialized) return;

    const unpaidRegular = getUnpaidInstallments(installments).filter(
      (i) => i.installmentNumber > 0,
    );
    const entrada =
      installments.find((i) => i.installmentNumber === 0 && i.status !== "cancelled") ??
      (sale.downPayment ? { expectedAmount: sale.downPayment } : null);

    const count = unpaidRegular.length || sale.installmentCount;
    const dueDate = sale.firstDueDate;

    setTotalAmount(formatBrlCurrencyFromNumber(sale.totalAmount));
    setDownPayment(
      entrada ? formatBrlCurrencyFromNumber(entrada.expectedAmount) : "",
    );
    setInstallmentCount(String(count));
    setFirstDueDate(dueDate);
    setUnpaidRows(buildUnpaidRows(unpaidRegular, count, dueDate, paidInstallments));
    setInitialized(true);
  }, [open, initialized, sale, installments, paidInstallments]);

  const totalParsed = parseBrlCurrencyInput(totalAmount);
  const downParsed = parseBrlCurrencyInput(downPayment);
  const countParsed = Number.parseInt(installmentCount, 10);
  const remaining = Math.max(0, totalParsed - downParsed - paidRegularTotal);
  const parsedUnpaidAmounts = unpaidRows.map((row) => parseBrlCurrencyInput(row.amount));
  const unpaidTotal = parsedUnpaidAmounts.reduce((sum, amount) => sum + amount, 0);
  const isBalanced = installmentAmountsMatchRemaining(parsedUnpaidAmounts, remaining);

  const handleCountChange = (raw: string) => {
    setInstallmentCount(raw);
    const count = Number.parseInt(raw, 10);
    if (!Number.isFinite(count) || count < 0) {
      setUnpaidRows([]);
      return;
    }
    const unpaidRegular = getUnpaidInstallments(installments).filter(
      (i) => i.installmentNumber > 0,
    );
    setUnpaidRows(buildUnpaidRows(unpaidRegular, count, firstDueDate, paidInstallments));
  };

  const handleFirstDueDateChange = (value: string) => {
    setFirstDueDate(value);
    setUnpaidRows((rows) =>
      rows.map((row, index) => ({
        ...row,
        dueDate: value ? addMonthsToIsoDate(value, index) : row.dueDate,
      })),
    );
  };

  const handleOpenChange = (next: boolean) => {
    if (!next) {
      setTotalAmount("");
      setDownPayment("");
      setInstallmentCount("0");
      setFirstDueDate("");
      setUnpaidRows([]);
    }
    onOpenChange(next);
  };

  const handleSubmit = async () => {
    if (!token) return;

    const total = parseBrlCurrencyInput(totalAmount);
    const down = parseBrlCurrencyInput(downPayment);
    const count = Number.parseInt(installmentCount, 10);

    if (total <= 0) {
      toast({ title: "Informe o valor total da venda", variant: "destructive" });
      return;
    }
    if (!Number.isFinite(count) || count < 0) {
      toast({ title: "Número de parcelas inválido", variant: "destructive" });
      return;
    }
    if (remaining > 0 && count === 0) {
      toast({
        title: "Informe o número de parcelas",
        variant: "destructive",
      });
      return;
    }
    if (remaining > 0 && count > 0 && !isBalanced) {
      toast({
        title: "A soma das parcelas deve ser igual ao saldo restante",
        variant: "destructive",
      });
      return;
    }

    setSaving(true);
    try {
      await updateTerms({
        token,
        saleId: sale._id,
        totalAmount: total,
        downPayment: down > 0 ? down : undefined,
        firstDueDate,
        unpaidInstallments: unpaidRows.map((row) => ({
          installmentNumber: row.installmentNumber,
          expectedAmount: parseBrlCurrencyInput(row.amount),
          dueDate: row.dueDate,
        })),
        today,
      });
      toast({ title: "Valor da venda atualizado" });
      handleOpenChange(false);
    } catch (e) {
      toast({
        title: "Erro ao atualizar venda",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={handleOpenChange}>
      <DialogContent fullscreenMobile className="max-w-lg">
        <DialogHeader>
          <DialogTitle>Editar valor da venda</DialogTitle>
        </DialogHeader>

        {paidInstallments.length > 0 && (
          <div className="rounded-lg border border-white/10 bg-muted/20 p-3 space-y-2">
            <p className="text-xs font-medium text-muted-foreground">
              Parcelas já pagas (não editáveis)
            </p>
            <div className="space-y-1 text-sm">
              {paidInstallments.map((installment) => (
                <div
                  key={installment._id}
                  className="flex justify-between gap-2 text-muted-foreground"
                >
                  <span>{formatInstallmentLabel(installment.installmentNumber)}</span>
                  <span>
                    {formatDueDateBr(installment.dueDate)} ·{" "}
                    {formatBrlCurrencyFromNumber(installment.expectedAmount)}
                  </span>
                </div>
              ))}
            </div>
          </div>
        )}

        <div className="space-y-4 pt-2">
          <div className="space-y-2">
            <Label htmlFor="editTotalAmount">Valor total da venda</Label>
            <Input
              id="editTotalAmount"
              inputMode="numeric"
              value={totalAmount}
              onChange={(e) => setTotalAmount(formatBrlCurrencyInput(e.target.value))}
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-2">
              <Label htmlFor="editDownPayment">Entrada</Label>
              <Input
                id="editDownPayment"
                inputMode="numeric"
                value={downPayment}
                disabled={entradaPaid}
                onChange={(e) => setDownPayment(formatBrlCurrencyInput(e.target.value))}
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="editInstallmentCount">Parcelas pendentes</Label>
              <Input
                id="editInstallmentCount"
                type="number"
                min={0}
                value={installmentCount}
                onChange={(e) => handleCountChange(e.target.value)}
              />
            </div>
          </div>

          <div className="space-y-2">
            <Label htmlFor="editFirstDueDate">Vencimento da 1ª parcela pendente</Label>
            <Input
              id="editFirstDueDate"
              type="date"
              value={firstDueDate}
              onChange={(e) => handleFirstDueDateChange(e.target.value)}
            />
          </div>

          {paidRegularTotal > 0 && (
            <p className="text-xs text-muted-foreground">
              Saldo para novas parcelas:{" "}
              {formatBrlCurrencyFromNumber(remaining)} (após entrada e parcelas pagas)
            </p>
          )}

          {countParsed > 0 && remaining > 0 && (
            <div className="space-y-2">
              <p className="text-xs font-medium text-muted-foreground">Parcelas pendentes</p>
              <div className="overflow-hidden rounded-lg border border-white/10">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="border-b border-white/10 bg-muted/30 text-left text-xs text-muted-foreground">
                      <th className="px-3 py-2 font-medium">Parcela</th>
                      <th className="px-3 py-2 font-medium">Vencimento</th>
                      <th className="px-3 py-2 font-medium">Valor</th>
                    </tr>
                  </thead>
                  <tbody>
                    {unpaidRows.map((row, index) => (
                      <tr key={row.installmentNumber} className="border-b border-white/5 last:border-0">
                        <td className="px-3 py-2 whitespace-nowrap">
                          {formatInstallmentLabel(row.installmentNumber)}
                        </td>
                        <td className="px-3 py-2 whitespace-nowrap text-muted-foreground">
                          {row.dueDate ? formatDueDateBr(row.dueDate) : "—"}
                        </td>
                        <td className="px-3 py-2">
                          <Input
                            inputMode="numeric"
                            value={row.amount}
                            onChange={(e) => {
                              const next = [...unpaidRows];
                              next[index] = {
                                ...row,
                                amount: formatBrlCurrencyInput(e.target.value),
                              };
                              setUnpaidRows(next);
                            }}
                            className="h-9 bg-background border-white/10"
                            aria-label={`Valor da ${formatInstallmentLabel(row.installmentNumber)}`}
                          />
                        </td>
                      </tr>
                    ))}
                  </tbody>
                  <tfoot>
                    <tr className="bg-muted/20 text-xs">
                      <td colSpan={2} className="px-3 py-2 font-medium text-muted-foreground">
                        Total das parcelas pendentes
                      </td>
                      <td className="px-3 py-2">
                        <p className={cn("font-medium tabular-nums", !isBalanced && "text-destructive")}>
                          {unpaidTotal.toLocaleString("pt-BR", {
                            style: "currency",
                            currency: "BRL",
                          })}
                        </p>
                        <p className="text-muted-foreground">
                          Saldo:{" "}
                          {remaining.toLocaleString("pt-BR", {
                            style: "currency",
                            currency: "BRL",
                          })}
                        </p>
                      </td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>
          )}
        </div>

        <DialogFooter>
          <Button variant="outline" onClick={() => handleOpenChange(false)}>
            Cancelar
          </Button>
          <Button onClick={handleSubmit} disabled={saving}>
            {saving ? "Salvando..." : "Salvar"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
