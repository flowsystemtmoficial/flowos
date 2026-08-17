import { useCallback, useMemo, useState } from "react";
import { useAction, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useToast } from "@/hooks/use-toast";
import type { MonthlyMatch } from "@/components/portal/PortalMonthlyCheckoutForm";
import type { PixCheckoutData, PortalContextData } from "../portalTypes";

type UseMonthlyCheckoutArgs = {
  portal: PortalContextData;
  subdomain: string;
  isCustom: boolean;
  searchName: string;
  submittedName: string;
  selectedMatchId: string | null;
};

export function useMonthlyCheckout(args: UseMonthlyCheckoutArgs) {
  const { toast } = useToast();
  const { portal, subdomain, isCustom, searchName, submittedName, selectedMatchId } = args;

  const initMonthlyCheckout = useAction(api.studentPublicPayments.initMonthlyPaymentCheckout);
  const [isLoading, setIsLoading] = useState(false);
  const [checkout, setCheckout] = useState<PixCheckoutData | null>(null);

  const lookupResult = useQuery(
    api.studentPublicPayments.lookupStudentsByName,
    submittedName.length >= 2 ? { subdomain, isCustom, name: submittedName } : "skip",
  );

  const matches: MonthlyMatch[] = useMemo(() => {
    if (!lookupResult || (lookupResult as { error?: string }).error !== null) return [];
    return ((lookupResult as { matches?: MonthlyMatch[] }).matches ?? []).map((m) => ({
      studentId: m.studentId,
      displayName: m.displayName,
      categoryLabel: m.categoryLabel,
      studentStatus: m.studentStatus ?? "active",
      paymentState: m.paymentState ?? "missing",
      referenceMonth: m.referenceMonth,
      amount: m.amount,
    }));
  }, [lookupResult]);

  const selectedMatch = useMemo(
    () => matches.find((m) => m.studentId === selectedMatchId) ?? null,
    [matches, selectedMatchId],
  );

  const handleSearch = useCallback(
    (value: string) => {
      const trimmed = value.trim();
      if (trimmed.length < 2) {
        toast({
          variant: "destructive",
          title: "Nome muito curto",
          description: "Digite pelo menos 2 caracteres.",
        });
        return false;
      }
      return true;
    },
    [toast],
  );

  const handleCheckout = useCallback(
    async (match: MonthlyMatch) => {
      setIsLoading(true);
      setCheckout(null);
      try {
        const result = await initMonthlyCheckout({
          subdomain,
          isCustom,
          studentId: match.studentId,
        });
        const data: PixCheckoutData = {
          ctId: result.ctId,
          paymentId: result.paymentId,
          amount: result.amount,
          studentName: result.studentName,
          studentPhone: result.studentPhone,
          studentEmail: result.studentEmail,
          pixQrCode: result.pixQrCode,
          pixError: result.pixError,
          hasStaticPix: result.hasStaticPix,
          pixKey: result.pixKey,
          pixRecipientName: result.pixRecipientName,
          pixRecipientCpf: result.pixRecipientCpf,
          pixBank: result.pixBank,
          pixIdentifier: result.pixIdentifier,
        };
        setCheckout(data);
        return data;
      } catch (error: unknown) {
        toast({
          variant: "destructive",
          title: "Erro ao iniciar pagamento",
          description: error instanceof Error ? error.message : "Tente novamente.",
        });
        return null;
      } finally {
        setIsLoading(false);
      }
    },
    [portal, subdomain, isCustom, initMonthlyCheckout, toast],
  );

  const resetCheckout = useCallback(() => setCheckout(null), []);

  return {
    lookupResult,
    matches,
    selectedMatch,
    searchName,
    submittedName,
    isLoading,
    checkout,
    handleSearch,
    handleCheckout,
    resetCheckout,
  };
}
