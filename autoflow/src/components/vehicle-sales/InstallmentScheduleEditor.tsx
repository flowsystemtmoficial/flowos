import { Input } from "@/components/ui/input";
import {
  formatBrlCurrencyFromNumber,
  formatBrlCurrencyInput,
  parseBrlCurrencyInput,
} from "@/lib/currencyInput";
import {
  addMonthsToIsoDate,
  computeEqualInstallmentAmounts,
  formatDueDateBr,
  formatInstallmentLabel,
  installmentAmountsMatchRemaining,
} from "@/lib/vehicleSales";
import { cn } from "@/lib/utils";

type InstallmentScheduleEditorProps = {
  remaining: number;
  installmentCount: number;
  firstDueDate: string;
  amounts: string[];
  onAmountsChange: (amounts: string[]) => void;
};

export function buildEqualInstallmentAmountInputs(
  remaining: number,
  count: number,
): string[] {
  return computeEqualInstallmentAmounts(remaining, count).map((amount) =>
    formatBrlCurrencyFromNumber(amount),
  );
}

export function InstallmentScheduleEditor({
  remaining,
  installmentCount,
  firstDueDate,
  amounts,
  onAmountsChange,
}: InstallmentScheduleEditorProps) {
  if (installmentCount <= 0 || remaining <= 0) {
    return null;
  }

  const parsedAmounts = amounts.map(parseBrlCurrencyInput);
  const totalAmounts = parsedAmounts.reduce((sum, amount) => sum + amount, 0);
  const isBalanced = installmentAmountsMatchRemaining(parsedAmounts, remaining);
  const difference = Math.round((totalAmounts - remaining) * 100) / 100;

  const handleAmountChange = (index: number, raw: string) => {
    const next = [...amounts];
    next[index] = formatBrlCurrencyInput(raw);
    onAmountsChange(next);
  };

  return (
    <div className="space-y-2">
      <p className="text-xs font-medium text-muted-foreground">Parcelas</p>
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
            {Array.from({ length: installmentCount }, (_, index) => {
              const installmentNumber = index + 1;
              const dueDate = firstDueDate
                ? addMonthsToIsoDate(firstDueDate, index)
                : "";

              return (
                <tr key={installmentNumber} className="border-b border-white/5 last:border-0">
                  <td className="px-3 py-2 whitespace-nowrap">
                    {formatInstallmentLabel(installmentNumber)}
                  </td>
                  <td className="px-3 py-2 whitespace-nowrap text-muted-foreground">
                    {dueDate ? formatDueDateBr(dueDate) : "—"}
                  </td>
                  <td className="px-3 py-2">
                    <Input
                      inputMode="numeric"
                      value={amounts[index] ?? ""}
                      onChange={(e) => handleAmountChange(index, e.target.value)}
                      className="h-9 bg-background border-white/10"
                      aria-label={`Valor da ${formatInstallmentLabel(installmentNumber)}`}
                    />
                  </td>
                </tr>
              );
            })}
          </tbody>
          <tfoot>
            <tr className="bg-muted/20 text-xs">
              <td colSpan={2} className="px-3 py-2 font-medium text-muted-foreground">
                Total das parcelas
              </td>
              <td className="px-3 py-2">
                <div className="space-y-1">
                  <p className={cn("font-medium tabular-nums", !isBalanced && "text-destructive")}>
                    {totalAmounts.toLocaleString("pt-BR", {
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
                  {!isBalanced && (
                    <p className="text-destructive">
                      Diferença:{" "}
                      {difference.toLocaleString("pt-BR", {
                        style: "currency",
                        currency: "BRL",
                      })}
                    </p>
                  )}
                </div>
              </td>
            </tr>
          </tfoot>
        </table>
      </div>
    </div>
  );
}
