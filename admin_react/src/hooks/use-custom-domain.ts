import { useState, useEffect, useRef, useMemo } from "react";
import { useMutation, useQuery, useAction } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useToast } from "@/hooks/use-toast";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";

export type DomainAvailabilityStatus = "available" | "unavailable" | "error" | null;

export interface DomainPixData {
  domainPaymentId: Id<"domainPayments">;
  amount: number;
  qr_code: string;
  qr_code_base64: string;
  ticket_url?: string;
  external_reference?: string;
  created_at: string;
  expires_at?: string;
}

export function useCustomDomain() {
  const { token, user } = useAuth();
  const { toast } = useToast();
  const { myCT } = useCt();
  const platformSettings = useQuery(api.platformSettings.getPublicSettings);
  const updateCT = useMutation(api.cts.updateCT);
  const startDomainPixPayment = useAction(api.domainPayments.startDomainPixPayment);
  const checkDomainAvailability = useAction(api.domains.checkAvailability);

  const [subdomain, setSubdomain] = useState("");
  const [customDomain, setCustomDomain] = useState("");
  const [isCheckingDomain, setIsCheckingDomain] = useState(false);
  const [isRequestingDomain, setIsRequestingDomain] = useState(false);
  const [isSavingSubdomain, setIsSavingSubdomain] = useState(false);
  const [showPaymentModal, setShowPaymentModal] = useState(false);
  const [domainPaymentId, setDomainPaymentId] = useState<Id<"domainPayments"> | null>(null);
  const [domainPixData, setDomainPixData] = useState<DomainPixData | null>(null);
  const [domainPixCopied, setDomainPixCopied] = useState(false);
  const [showDomainPixCopyPaste, setShowDomainPixCopyPaste] = useState(false);
  const [domainPaymentSuccess, setDomainPaymentSuccess] = useState(false);
  const [domainStatus, setDomainStatus] = useState<DomainAvailabilityStatus>(null);

  const trackedDomainPaymentId = domainPaymentId ?? myCT?.customDomainPaymentId ?? null;
  const domainPayment = useQuery(
    api.domainPayments.getMyDomainPayment,
    token && trackedDomainPaymentId ? { token, domainPaymentId: trackedDomainPaymentId } : "skip",
  );

  const domainPaymentToastShownRef = useRef(false);

  useEffect(() => {
    if (myCT) {
      setSubdomain(myCT.subdomain || "");
      setCustomDomain(myCT.customDomain || "");
    }
  }, [myCT]);

  useEffect(() => {
    if (myCT?.customDomainPaymentId && myCT.customDomainPaymentId !== domainPaymentId) {
      setDomainPaymentId(myCT.customDomainPaymentId);
    }
  }, [myCT?.customDomainPaymentId, domainPaymentId]);

  const isDomainPaymentPaid = useMemo(
    () =>
      domainPayment?.status === "paid" ||
      myCT?.customDomainPaymentStatus === "paid" ||
      Boolean(myCT?.customDomainPaidAt),
    [domainPayment?.status, myCT?.customDomainPaymentStatus, myCT?.customDomainPaidAt],
  );

  useEffect(() => {
    if (isDomainPaymentPaid) {
      setDomainPaymentSuccess(true);
      return;
    }

    if (!domainPayment) {
      setDomainPaymentSuccess(false);
      return;
    }

    if (domainPayment.qr_code && domainPayment.qr_code_base64) {
      setDomainPixData({
        domainPaymentId: domainPayment._id,
        amount: domainPayment.amount,
        qr_code: domainPayment.qr_code,
        qr_code_base64: domainPayment.qr_code_base64,
        ticket_url: domainPayment.ticket_url,
        external_reference: domainPayment.external_reference,
        created_at: new Date(domainPayment.createdAt).toISOString(),
        expires_at: new Date(domainPayment.updatedAt + 5 * 60 * 1000).toISOString(),
      });
    }

    if (domainPayment.status === "paid") {
      setDomainPaymentSuccess(true);
      if (!domainPaymentToastShownRef.current) {
        domainPaymentToastShownRef.current = true;
        toast({
          title: "Pagamento confirmado!",
          description: "Recebemos o pagamento do domínio e a tela foi atualizada automaticamente.",
        });
      }
    } else {
      setDomainPaymentSuccess(false);
      domainPaymentToastShownRef.current = false;
    }
  }, [domainPayment, toast, isDomainPaymentPaid]);

  useEffect(() => {
    if (showPaymentModal) {
      setShowDomainPixCopyPaste(false);
    }
  }, [showPaymentModal]);

  useEffect(() => {
    if (!customDomain || customDomain === myCT?.customDomain) {
      setDomainStatus(null);
      return;
    }

    const domainRegex = /^[a-z0-9]+([\-\.]{1}[a-z0-9]+)*\.[a-z]{2,5}(:[0-9]{1,5})?(\/.*)?$/;
    if (!domainRegex.test(customDomain)) {
      setDomainStatus(null);
      return;
    }

    const timer = setTimeout(async () => {
      setIsCheckingDomain(true);
      try {
        const result = await checkDomainAvailability({ domain: customDomain });
        setDomainStatus(result.available ? "available" : "unavailable");
      } catch {
        setDomainStatus("error");
      } finally {
        setIsCheckingDomain(false);
      }
    }, 1000);

    return () => clearTimeout(timer);
  }, [customDomain, myCT?.customDomain, checkDomainAvailability]);

  const handleSaveSubdomain = async () => {
    if (!token || !myCT) return;
    if (!subdomain.trim()) {
      toast({
        variant: "destructive",
        title: "Subdomínio obrigatório",
        description: "Informe um subdomínio para salvar.",
      });
      return;
    }

    setIsSavingSubdomain(true);
    try {
      await updateCT({
        token,
        subdomain: subdomain.trim().toLowerCase(),
      });
      toast({
        title: "Subdomínio salvo!",
        description: `Seu endereço: ${subdomain}.fightflowtm.com.br`,
      });
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao salvar",
        description: error instanceof Error ? error.message : "Erro desconhecido",
      });
    } finally {
      setIsSavingSubdomain(false);
    }
  };

  const handleRequestDomain = () => {
    if (!token || !customDomain || domainStatus !== "available") return;
    setShowPaymentModal(true);
  };

  const confirmPaymentAndRequest = async () => {
    if (!token || !customDomain) return;

    setIsRequestingDomain(true);
    try {
      const pixPayment = await startDomainPixPayment({
        token,
        domain: customDomain,
      });

      setDomainPaymentId(pixPayment.domainPaymentId);
      setDomainPixData(pixPayment);
      setDomainPaymentSuccess(false);
      setDomainPixCopied(false);
      setShowDomainPixCopyPaste(false);

      toast({
        title: "QR Code gerado!",
        description:
          "A cobrança foi registrada no sistema. Pague via Pix e acompanharemos a confirmação em tempo real.",
      });
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao gerar cobrança",
        description: error instanceof Error ? error.message : "Erro desconhecido",
      });
    } finally {
      setIsRequestingDomain(false);
    }
  };

  const effectivePixData: DomainPixData | null = isDomainPaymentPaid
    ? null
    : domainPayment?.qr_code_base64
      ? {
          domainPaymentId: domainPayment._id,
          amount: domainPayment.amount,
          qr_code: domainPayment.qr_code!,
          qr_code_base64: domainPayment.qr_code_base64,
          ticket_url: domainPayment.ticket_url,
          external_reference: domainPayment.external_reference,
          created_at: new Date(domainPayment.createdAt).toISOString(),
          expires_at: new Date(domainPayment.updatedAt + 5 * 60 * 1000).toISOString(),
        }
      : domainPixData;

  const copyDomainPixCode = async () => {
    if (!effectivePixData?.qr_code) return;

    try {
      await navigator.clipboard.writeText(effectivePixData.qr_code);
      setDomainPixCopied(true);
      toast({
        title: "Código Pix copiado!",
        description: "Cole o código no app do banco para concluir o pagamento.",
      });
      window.setTimeout(() => setDomainPixCopied(false), 2500);
    } catch {
      toast({
        variant: "destructive",
        title: "Não foi possível copiar",
        description: "Copie manualmente o código Pix exibido na tela.",
      });
    }
  };

  const paymentStatusLabel = isDomainPaymentPaid
    ? "Pagamento confirmado"
    : effectivePixData?.qr_code
      ? "Aguardando pagamento"
      : "Pagamento não iniciado";

  const isDomainPixView = Boolean(effectivePixData?.qr_code);

  const timelineStep =
    myCT?.customDomainStatus === "active"
      ? 4
      : myCT?.customDomainStatus === "pending"
        ? isDomainPaymentPaid
          ? 3
          : 2
        : domainStatus === "available" || effectivePixData
          ? 1
          : 0;

  const savedSubdomain = myCT?.subdomain?.trim() ?? "";
  const isSubdomainComplete = savedSubdomain.length > 0;

  return {
    myCT,
    platformSettings,
    subdomain,
    setSubdomain,
    customDomain,
    setCustomDomain,
    domainStatus,
    isCheckingDomain,
    isRequestingDomain,
    isSavingSubdomain,
    showPaymentModal,
    setShowPaymentModal,
    domainPaymentSuccess,
    isDomainPaymentPaid,
    showDomainPixCopyPaste,
    setShowDomainPixCopyPaste,
    domainPixCopied,
    effectivePixData,
    paymentStatusLabel,
    isDomainPixView,
    timelineStep,
    isSubdomainComplete,
    handleSaveSubdomain,
    handleRequestDomain,
    confirmPaymentAndRequest,
    copyDomainPixCode,
  };
}
