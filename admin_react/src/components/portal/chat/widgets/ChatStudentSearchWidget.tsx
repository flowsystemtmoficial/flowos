import { Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  MonthlyMatchList,
  MonthlySearchBox,
  MonthlyStudentCard,
  MonthlySubmitButton,
  MonthlyPaidSuccess,
  MonthlyInactiveNotice,
  MonthlyDailyPlanNotice,
  type MonthlyMatch,
} from "@/components/portal/PortalMonthlyCheckoutForm";
import type { PortalContextData } from "../portalTypes";

type ChatStudentSearchWidgetProps = {
  mode: "daily" | "monthly";
  primaryColor: string;
  portal: PortalContextData;
  searchName: string;
  submittedName: string;
  onSearchNameChange: (v: string) => void;
  onSearch: () => void;
  onClearSearch: () => void;
  lookupLoading?: boolean;
  lookupError?: string | null;
  matches: MonthlyMatch[];
  selectedMatch: MonthlyMatch | null;
  onSelectMatch: (m: MonthlyMatch | null) => void;
  onConfirm?: () => void;
  onStartCheckout?: (match: MonthlyMatch) => void;
  isCheckoutLoading?: boolean;
  busy?: boolean;
};

export function ChatStudentSearchWidget({
  mode,
  primaryColor,
  portal,
  searchName,
  submittedName,
  onSearchNameChange,
  onSearch,
  onClearSearch,
  lookupLoading,
  lookupError,
  matches,
  selectedMatch,
  onSelectMatch,
  onConfirm,
  onStartCheckout,
  isCheckoutLoading,
  busy,
}: ChatStudentSearchWidgetProps) {
  const canPayMonthly =
    mode === "monthly" &&
    selectedMatch &&
    ["pending", "late", "missing"].includes(selectedMatch.paymentState);

  return (
    <div className="space-y-4">
      {!selectedMatch && (
        <>
          <MonthlySearchBox
            searchName={searchName}
            onSearchNameChange={onSearchNameChange}
            onSearch={onSearch}
            primaryColor={primaryColor}
          />
          {lookupLoading && (
            <div className="flex justify-center py-4">
              <Loader2 className="h-6 w-6 animate-spin" style={{ color: primaryColor }} />
            </div>
          )}
          {submittedName && lookupError === "name_too_short" && (
            <p className="text-center text-xs text-muted-foreground">
              Digite pelo menos 2 caracteres.
            </p>
          )}
          {submittedName && !lookupLoading && matches.length > 0 && (
            <MonthlyMatchList
              matches={matches}
              submittedName={submittedName}
              primaryColor={primaryColor}
              onSelect={onSelectMatch}
              onNewSearch={onClearSearch}
            />
          )}
          {submittedName && !lookupLoading && matches.length === 0 && lookupError === null && (
            <div className="rounded-xl border border-dashed border-white/15 p-4 text-center text-sm">
              <p className="font-semibold">Não encontramos esse nome</p>
              <Button
                type="button"
                variant="outline"
                size="sm"
                className="mt-2"
                onClick={onClearSearch}
              >
                Nova busca
              </Button>
            </div>
          )}
        </>
      )}

      {selectedMatch && mode === "monthly" && (
        <div className="space-y-3">
          {selectedMatch.paymentState === "paid" && <MonthlyPaidSuccess />}
          {selectedMatch.paymentState === "inactive_student" && <MonthlyInactiveNotice />}
          {selectedMatch.paymentState === "daily_plan" && <MonthlyDailyPlanNotice />}
          <MonthlyStudentCard match={selectedMatch} primaryColor={primaryColor} />
          {canPayMonthly && onStartCheckout && (
            <MonthlySubmitButton
              primaryColor={primaryColor}
              isLoading={!!isCheckoutLoading}
              disabled={!!isCheckoutLoading}
              isLate={selectedMatch.paymentState === "late"}
              onClick={() => onStartCheckout(selectedMatch)}
            />
          )}
          <Button
            type="button"
            variant="ghost"
            size="sm"
            className="w-full"
            onClick={() => onSelectMatch(null)}
          >
            Escolher outro cadastro
          </Button>
        </div>
      )}

      {selectedMatch && mode === "daily" && onConfirm && (
        <div className="space-y-3">
          <div className="rounded-xl border border-white/10 bg-background/20 p-3">
            <p className="text-xs font-bold uppercase text-muted-foreground">Cadastro encontrado</p>
            <p className="mt-1 font-bold">{selectedMatch.displayName}</p>
            {selectedMatch.categoryLabel && (
              <p className="text-xs text-muted-foreground">{selectedMatch.categoryLabel}</p>
            )}
          </div>
          <Button
            type="button"
            className="w-full rounded-xl text-white"
            style={{ backgroundColor: primaryColor }}
            disabled={busy}
            onClick={onConfirm}
          >
            {busy ? <Loader2 className="h-4 w-4 animate-spin" /> : "Continuar para pagamento"}
          </Button>
          <Button
            type="button"
            variant="ghost"
            size="sm"
            className="w-full"
            onClick={() => onSelectMatch(null)}
          >
            Nova busca
          </Button>
        </div>
      )}
    </div>
  );
}
