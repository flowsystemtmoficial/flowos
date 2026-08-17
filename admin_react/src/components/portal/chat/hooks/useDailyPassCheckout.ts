import { useCallback, useMemo, useState } from "react";
import { useAction, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useToast } from "@/hooks/use-toast";
import {
  getPackSessionMinDate,
  isCalendarDateBefore,
  PACK_SESSION_MAX_PAST_DAYS,
} from "@/lib/calendar-date";
import type {
  PortalCategoryOption,
  DailyPassMode,
} from "@/components/portal/DailyPassCheckoutForm";
import type { DailyLookupMode, PixCheckoutData, PortalContextData } from "../portalTypes";

type DailyMatch = {
  studentId: Id<"members">;
  displayName: string;
  categoryId?: Id<"categories">;
  categoryLabel?: string;
  phoneMasked?: string;
};

type UseDailyPassCheckoutArgs = {
  portal: PortalContextData;
  subdomain: string;
  isCustom: boolean;
  lookupMode: DailyLookupMode;
  mode: DailyPassMode;
  name: string;
  phone: string;
  categoryId: string;
  packDates: string[];
  searchName: string;
  submittedName: string;
  selectedMatchId: string | null;
};

function buildCheckoutFromDayPassResult(result: {
  ctId: Id<"unidades">;
  paymentId: Id<"payments">;
  amount: number;
  studentName?: string;
  studentPhone?: string;
  pixQrCode?: string;
  pixError?: string;
  hasStaticPix?: boolean;
  isDynamicPix?: boolean;
}): PixCheckoutData {
  const pixCode = result.pixQrCode?.trim();
  const hasStaticPix = result.hasStaticPix ?? Boolean(pixCode);
  return {
    ctId: result.ctId,
    paymentId: result.paymentId,
    amount: result.amount,
    studentName: result.studentName,
    studentPhone: result.studentPhone,
    pixQrCode: pixCode,
    hasStaticPix,
    pixError:
      result.pixError ??
      (hasStaticPix
        ? undefined
        : "Pix ainda não configurado. Configure em Financeiro → Banco ou fale com a recepção."),
  };
}

export function useDailyPassCheckout(args: UseDailyPassCheckoutArgs) {
  const { toast } = useToast();
  const {
    portal,
    subdomain,
    isCustom,
    lookupMode,
    mode,
    name,
    phone,
    categoryId,
    packDates,
    searchName,
    submittedName,
    selectedMatchId,
  } = args;

  const initDayPassCheckout = useAction(api.studentPublicPayments.initDayPassCheckout);
  const initDayPassPackCheckout = useAction(api.studentPublicPayments.initDayPassPackCheckout);
  const initDayPassCheckoutForStudent = useAction(
    api.studentPublicPayments.initDayPassCheckoutForStudent,
  );
  const initDayPassPackCheckoutForStudent = useAction(
    api.studentPublicPayments.initDayPassPackCheckoutForStudent,
  );

  const [isLoading, setIsLoading] = useState(false);
  const [checkout, setCheckout] = useState<PixCheckoutData | null>(null);
  const [checkoutMode, setCheckoutMode] = useState<DailyPassMode>("single");
  const [packSessionDates, setPackSessionDates] = useState<string[]>([]);

  const dailyPlan = portal.dailyPlans[0] ?? null;
  const categories = portal.categories;
  const packSessionMinDate = getPackSessionMinDate();

  const filledPackDates = useMemo(
    () => packDates.map((d) => d.trim()).filter(Boolean),
    [packDates],
  );

  const packTotalAmount = dailyPlan ? filledPackDates.length * dailyPlan.amount : 0;

  const lookupResult = useQuery(
    api.studentPublicPayments.lookupDayPassStudentsByName,
    lookupMode === "existing" && submittedName.length >= 2 && !checkout
      ? { subdomain, isCustom, name: submittedName }
      : "skip",
  );

  const matches: DailyMatch[] = useMemo(() => {
    if (!lookupResult || (lookupResult as { error?: string }).error !== null) return [];
    return ((lookupResult as { matches?: DailyMatch[] }).matches ?? []) as DailyMatch[];
  }, [lookupResult]);

  const selectedMatch = useMemo(
    () => matches.find((m) => m.studentId === selectedMatchId) ?? null,
    [matches, selectedMatchId],
  );

  const handleSearch = useCallback(
    (searchValue: string) => {
      const trimmed = searchValue.trim();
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

  const handleSingleCheckout = useCallback(async () => {
    if (!dailyPlan || !name.trim() || !categoryId) {
      toast({
        variant: "destructive",
        title: "Dados incompletos",
        description: !dailyPlan
          ? "Diária indisponível no momento."
          : !categoryId
            ? "Selecione a turma em que vai treinar."
            : "Informe seu nome.",
      });
      return null;
    }

    setIsLoading(true);
    try {
      const result = selectedMatch
        ? await initDayPassCheckoutForStudent({
            subdomain,
            isCustom,
            studentId: selectedMatch.studentId,
          })
        : await initDayPassCheckout({
            subdomain,
            isCustom,
            planId: dailyPlan._id,
            categoryId: categoryId as Id<"categories">,
            name: name.trim(),
            phone: phone.trim() || undefined,
          });
      const data = buildCheckoutFromDayPassResult(result);
      setCheckoutMode("single");
      setPackSessionDates([]);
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
  }, [
    portal,
    dailyPlan,
    name,
    phone,
    categoryId,
    selectedMatch,
    subdomain,
    isCustom,
    initDayPassCheckout,
    initDayPassCheckoutForStudent,
    toast,
  ]);

  const handlePackCheckout = useCallback(async () => {
    if (!dailyPlan || !name.trim() || !categoryId) {
      toast({
        variant: "destructive",
        title: "Dados incompletos",
        description: "Preencha nome e turma.",
      });
      return null;
    }
    if (filledPackDates.length < 2) {
      toast({
        variant: "destructive",
        title: "Pacote incompleto",
        description: "Escolha pelo menos 2 datas de treino.",
      });
      return null;
    }
    const unique = new Set(filledPackDates);
    if (unique.size !== filledPackDates.length) {
      toast({
        variant: "destructive",
        title: "Datas repetidas",
        description: "Remova datas duplicadas.",
      });
      return null;
    }
    for (const d of filledPackDates) {
      if (isCalendarDateBefore(d, packSessionMinDate)) {
        toast({
          variant: "destructive",
          title: "Data inválida",
          description: `Escolha datas a partir de ${packSessionMinDate.split("-").reverse().join("/")}.`,
        });
        return null;
      }
    }

    setIsLoading(true);
    try {
      const result = selectedMatch
        ? await initDayPassPackCheckoutForStudent({
            subdomain,
            isCustom,
            studentId: selectedMatch.studentId,
            sessionDates: filledPackDates,
          })
        : await initDayPassPackCheckout({
            subdomain,
            isCustom,
            planId: dailyPlan._id,
            categoryId: categoryId as Id<"categories">,
            name: name.trim(),
            phone: phone.trim() || undefined,
            sessionDates: filledPackDates,
          });
      const data = buildCheckoutFromDayPassResult(result);
      setCheckoutMode("pack");
      setPackSessionDates(filledPackDates);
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
  }, [
    portal,
    dailyPlan,
    name,
    phone,
    categoryId,
    filledPackDates,
    selectedMatch,
    subdomain,
    isCustom,
    packSessionMinDate,
    initDayPassPackCheckout,
    initDayPassPackCheckoutForStudent,
    toast,
  ]);

  const resetCheckout = useCallback(() => {
    setCheckout(null);
    setPackSessionDates([]);
  }, []);

  return {
    dailyPlan,
    categories: categories as PortalCategoryOption[],
    packSessionMinDate,
    packTotalAmount,
    filledPackDates,
    isLoading,
    checkout,
    checkoutMode,
    packSessionDates,
    lookupResult,
    matches,
    selectedMatch,
    searchName,
    submittedName,
    handleSearch,
    handleSingleCheckout,
    handlePackCheckout,
    resetCheckout,
  };
}
