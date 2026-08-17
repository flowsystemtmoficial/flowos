import { useCallback, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useToast } from "@/hooks/use-toast";
import type { PixCheckoutData, PortalContextData, PortalDraft } from "../portalTypes";

type UsePortalSponsorCheckoutArgs = {
  portal: PortalContextData;
  draft: PortalDraft;
};

export function usePortalSponsorCheckout({ portal, draft }: UsePortalSponsorCheckoutArgs) {
  const { toast } = useToast();
  const registerSupporter = useMutation(api.sponsorPublic.registerSupporter);
  const initSupporterMonthlyPix = useMutation(api.sponsorPublic.initSupporterMonthlyPix);

  const [isLoading, setIsLoading] = useState(false);
  const [checkout, setCheckout] = useState<PixCheckoutData | null>(null);

  const resetCheckout = useCallback(() => {
    setCheckout(null);
  }, []);

  const submitRegistration = useCallback(async (): Promise<boolean> => {
    if (
      !draft.sponsorPlanId ||
      !draft.sponsorName.trim() ||
      !draft.sponsorEmail.trim() ||
      !draft.sponsorLogoStorageId
    ) {
      toast({
        variant: "destructive",
        title: "Dados incompletos",
        description: "Preencha todos os campos obrigatórios antes de continuar.",
      });
      return false;
    }

    setIsLoading(true);
    try {
      const reg = await registerSupporter({
        ctId: portal.ctId,
        planId: draft.sponsorPlanId as Id<"sponsorPlans">,
        name: draft.sponsorName.trim(),
        email: draft.sponsorEmail.trim(),
        phone: draft.sponsorPhone.trim() || undefined,
        website: draft.sponsorWebsite.trim() || undefined,
        logoStorageId: draft.sponsorLogoStorageId as Id<"_storage">,
      });

      const pix = await initSupporterMonthlyPix({
        ctId: portal.ctId,
        sponsorId: reg.sponsorId,
        email: draft.sponsorEmail.trim(),
      });

      setCheckout({
        ctId: portal.ctId,
        paymentId: pix.paymentId,
        amount: pix.amount,
        studentName: draft.sponsorName.trim(),
        studentEmail: draft.sponsorEmail.trim(),
        studentPhone: draft.sponsorPhone.trim(),
        pixQrCode: pix.pixQrCode,
        pixKey: pix.pixKey,
        pixRecipientName: pix.pixRecipientName,
        pixRecipientCpf: pix.pixRecipientCpf,
        pixBank: pix.pixBank,
        pixIdentifier: pix.pixIdentifier,
        pixError: pix.pixError,
        hasStaticPix: pix.hasStaticPix,
      });

      return true;
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro no cadastro",
        description: error instanceof Error ? error.message : "Tente novamente.",
      });
      return false;
    } finally {
      setIsLoading(false);
    }
  }, [
    draft.sponsorEmail,
    draft.sponsorLogoStorageId,
    draft.sponsorName,
    draft.sponsorPhone,
    draft.sponsorPlanId,
    draft.sponsorWebsite,
    initSupporterMonthlyPix,
    portal.ctId,
    registerSupporter,
    toast,
  ]);

  return {
    checkout,
    isLoading,
    submitRegistration,
    resetCheckout,
  };
}
