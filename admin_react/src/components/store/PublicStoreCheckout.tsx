import { useEffect, useMemo, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { ArrowRight, Banknote, Loader2, QrCode } from "lucide-react";
import {
  StoreCheckoutBuyer,
  type StoreBuyerMode,
  type StoreStudentMatch,
} from "@/components/store/StoreCheckoutBuyer";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { Button } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import { formatCurrency, cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";
import type { StoreCart, StoreOrderCreatedResult } from "@/components/store/PublicStoreCatalog";

type CartLine = {
  productId: string;
  qty: number;
  priceCents: number;
};

export type PublicStoreCheckoutProps = {
  ctId: Id<"unidades">;
  cart: StoreCart;
  buyerMode: StoreBuyerMode;
  layout?: "portal" | "landing";
  variant?: "default" | "dedicated";
  primaryColor?: string;
  onOrderCreated: (result: StoreOrderCreatedResult) => void | Promise<void>;
  checkoutDisabled?: boolean;
  checkoutPhase?: "full" | "buyer" | "payment";
  onBuyerValidated?: () => void;
  showBuyerModeTabs?: boolean;
  showSectionTitle?: boolean;
  initialBuyer?: {
    name: string;
    email: string;
    phone: string;
    mode?: StoreBuyerMode;
  };
};

export function PublicStoreCheckout({
  ctId,
  cart,
  buyerMode: initialBuyerMode,
  layout = "landing",
  variant = "default",
  primaryColor = "#f97316",
  onOrderCreated,
  checkoutDisabled = false,
  checkoutPhase = "full",
  onBuyerValidated,
  showBuyerModeTabs = false,
  showSectionTitle = true,
  initialBuyer,
}: PublicStoreCheckoutProps) {
  const { toast } = useToast();
  const createOrder = useMutation(api.store.createOrder);
  const createCashOrder = useMutation(api.store.createCashOrder);

  const [buyerName, setBuyerName] = useState("");
  const [buyerEmail, setBuyerEmail] = useState("");
  const [buyerPhone, setBuyerPhone] = useState("");
  const [paymentMethod, setPaymentMethod] = useState<"pix" | "cash">("pix");
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [buyerState, setBuyerState] = useState<{
    mode: StoreBuyerMode;
    selectedStudent: StoreStudentMatch | null;
  }>({ mode: initialBuyerMode, selectedStudent: null });

  const isDedicated = variant === "dedicated";
  const accentColor = primaryColor;

  const cartLines = useMemo(() => {
    const list: CartLine[] = [];
    for (const [productId, entry] of Object.entries(cart)) {
      if (entry.qty > 0) {
        list.push({ productId, qty: entry.qty, priceCents: entry.priceCents });
      }
    }
    return list;
  }, [cart]);

  const totalCents = useMemo(() => {
    return cartLines.reduce((acc, line) => acc + line.priceCents * line.qty, 0);
  }, [cartLines]);

  const totalAmount = totalCents / 100;

  const pixPreview = useQuery(
    api.store.getStorePixPreview,
    totalCents > 0 ? { ctId, amount: totalAmount } : "skip",
  );

  const pixAvailable = Boolean(pixPreview?.hasStaticPix && !pixPreview.pixError);

  useEffect(() => {
    if (pixPreview === undefined) return;
    if (!pixAvailable && paymentMethod === "pix") {
      setPaymentMethod("cash");
    }
  }, [pixAvailable, paymentMethod, pixPreview]);

  useEffect(() => {
    const mode = initialBuyer?.mode ?? initialBuyerMode;
    setBuyerState({ mode, selectedStudent: null });
    setBuyerName(initialBuyer?.name ?? "");
    setBuyerEmail(initialBuyer?.email ?? "");
    setBuyerPhone(initialBuyer?.phone ?? "");
  }, [
    initialBuyerMode,
    initialBuyer?.name,
    initialBuyer?.email,
    initialBuyer?.phone,
    initialBuyer?.mode,
  ]);

  const canContinueFromBuyer = useMemo(() => {
    if (buyerState.mode === "student") {
      return buyerState.selectedStudent != null;
    }
    return (
      buyerName.trim().length > 0 && buyerEmail.trim().length > 0 && buyerPhone.trim().length > 0
    );
  }, [buyerState, buyerName, buyerEmail, buyerPhone]);

  const resolveBuyerData = () => {
    const selectedStudent = buyerState.mode === "student" ? buyerState.selectedStudent : null;
    return {
      selectedStudent,
      name: (selectedStudent?.displayName ?? buyerName).trim(),
      email: buyerEmail.trim(),
      phone: buyerPhone.trim(),
    };
  };

  const validateBuyer = (): boolean => {
    const { selectedStudent, name, email, phone } = resolveBuyerData();

    if (buyerState.mode === "student" && !selectedStudent) {
      toast({
        variant: "destructive",
        title: "Selecione o aluno",
        description: showBuyerModeTabs
          ? "Busque seu nome na aba Aluno ou use Cliente externo."
          : "Busque seu nome no cadastro da academia.",
      });
      return false;
    }

    if (buyerState.mode === "student" && selectedStudent) {
      return true;
    }

    if (!name) {
      toast({
        variant: "destructive",
        title: "Dados obrigatórios",
        description: "Informe o nome para finalizar o pedido.",
      });
      return false;
    }
    if (!email) {
      toast({
        variant: "destructive",
        title: selectedStudent ? "Email não cadastrado" : "Dados obrigatórios",
        description: selectedStudent
          ? "Seu cadastro não tem email. Peça para a recepção atualizar ou escolha Cliente externo."
          : "Informe o email para finalizar o pedido.",
      });
      return false;
    }
    if (!phone) {
      toast({
        variant: "destructive",
        title: selectedStudent ? "Telefone não cadastrado" : "Dados obrigatórios",
        description: selectedStudent
          ? "Seu cadastro não tem telefone. Peça para a recepção atualizar ou escolha Cliente externo."
          : "Informe o telefone para finalizar o pedido.",
      });
      return false;
    }

    return true;
  };

  const continueFromBuyer = () => {
    if (!validateBuyer()) return;
    onBuyerValidated?.();
  };

  const checkout = async () => {
    if (cartLines.length === 0) {
      toast({
        variant: "destructive",
        title: "Carrinho vazio",
        description: "Adicione pelo menos 1 item.",
      });
      return;
    }
    if (!validateBuyer()) return;

    const { selectedStudent, name, email, phone } = resolveBuyerData();

    if (paymentMethod === "pix" && !pixAvailable) {
      toast({
        variant: "destructive",
        title: "Pix indisponível",
        description: "Pix da loja ainda não está disponível. Escolha pagamento em dinheiro.",
      });
      return;
    }

    setIsSubmitting(true);
    try {
      const items = cartLines.map((l) => ({
        productId: l.productId as Id<"storeProducts">,
        qty: l.qty,
      }));
      const guest = { name, email, phone };
      const buyerStudentId = selectedStudent?.studentId;

      const orderPayload = {
        ctId,
        guest,
        items,
        ...(buyerStudentId ? { buyerStudentId } : {}),
      };

      const result =
        paymentMethod === "cash"
          ? await createCashOrder(orderPayload)
          : await createOrder(orderPayload);

      const totalAmountCents =
        "totalAmountCents" in result && result.totalAmountCents != null
          ? result.totalAmountCents
          : totalCents;
      const expectedAmount =
        "expectedAmount" in result && result.expectedAmount != null
          ? result.expectedAmount
          : totalCents / 100;
      const resolvedGuestEmail =
        "guestEmail" in result && result.guestEmail ? result.guestEmail : email;
      const resolvedGuestName = "guestName" in result && result.guestName ? result.guestName : name;
      const resolvedGuestPhone =
        "guestPhone" in result && result.guestPhone ? result.guestPhone : phone;

      await onOrderCreated({
        orderId: result.orderId,
        paymentId: result.paymentId,
        totalAmountCents,
        expectedAmount,
        paymentMethod,
        guestEmail: resolvedGuestEmail,
        guestName: resolvedGuestName,
        guestPhone: resolvedGuestPhone,
      });
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : "Tente novamente.";
      toast({
        variant: "destructive",
        title: "Não foi possível criar o pedido",
        description: message,
      });
    } finally {
      setIsSubmitting(false);
    }
  };

  const usePrimaryAccent = layout === "portal" || isDedicated;

  const pixUnavailableAlert =
    !pixAvailable && pixPreview !== undefined ? (
      <Alert className="border-amber-500/30 bg-amber-500/10">
        <AlertTitle className="text-sm">Pix indisponível</AlertTitle>
        <AlertDescription className="text-xs">
          {pixPreview.pixError ??
            "Pix da loja ainda não está disponível. Você pode reservar e pagar em dinheiro na recepção."}
        </AlertDescription>
      </Alert>
    ) : null;

  const buyerSection = (
    <>
      <StoreCheckoutBuyer
        ctId={ctId}
        primaryColor={primaryColor}
        buyerName={buyerName}
        buyerEmail={buyerEmail}
        buyerPhone={buyerPhone}
        onBuyerNameChange={setBuyerName}
        onBuyerEmailChange={setBuyerEmail}
        onBuyerPhoneChange={setBuyerPhone}
        initialMode={initialBuyerMode}
        showModeTabs={showBuyerModeTabs}
        onBuyerStateChange={setBuyerState}
        disabled={isSubmitting || checkoutDisabled}
        portalStyle={isDedicated || (layout === "portal" && !showBuyerModeTabs)}
      />
    </>
  );

  const cashSelectedStyle = isDedicated
    ? {
        borderColor: `${accentColor}cc`,
        backgroundColor: `${accentColor}18`,
        boxShadow: `0 0 0 1px ${accentColor}40`,
      }
    : undefined;

  const paymentSection = (
    <>
      {(layout === "portal" || isDedicated) && pixUnavailableAlert}

      <div className="space-y-3">
        {checkoutPhase === "full" && (
          <Label className="text-[10px] font-black uppercase tracking-widest text-muted-foreground ml-1">
            Forma de pagamento
          </Label>
        )}
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <button
            type="button"
            role="radio"
            aria-checked={paymentMethod === "pix"}
            aria-label="Pagamento via Pix"
            disabled={!pixAvailable || pixPreview === undefined}
            onClick={() => setPaymentMethod("pix")}
            className={cn(
              "relative flex flex-col items-start gap-2.5 p-4 rounded-2xl border-2 transition-all text-left",
              (!pixAvailable || pixPreview === undefined) && "cursor-not-allowed opacity-50",
              paymentMethod === "pix"
                ? "border-blue-500/80 bg-blue-500/10 shadow-[0_0_0_1px_rgba(59,130,246,0.25)]"
                : layout === "portal" || isDedicated
                  ? "border-white/10 bg-background/30 hover:border-blue-500/40"
                  : "border-border bg-muted/10 hover:border-blue-500/40",
            )}
          >
            {paymentMethod === "pix" && (
              <span className="absolute right-3 top-3 h-2 w-2 rounded-full bg-blue-500" />
            )}
            <QrCode className="w-5 h-5 text-blue-500" />
            <span className="text-xs font-black uppercase tracking-widest">Pix</span>
            <span className="text-[10px] text-muted-foreground font-medium leading-relaxed">
              Pague agora com QR Code
            </span>
          </button>
          <button
            type="button"
            role="radio"
            aria-checked={paymentMethod === "cash"}
            aria-label="Pagamento em dinheiro na recepção"
            onClick={() => setPaymentMethod("cash")}
            className={cn(
              "relative flex flex-col items-start gap-2.5 p-4 rounded-2xl border-2 transition-all text-left",
              paymentMethod === "cash" && !isDedicated
                ? "border-amber-500/80 bg-amber-500/10 shadow-[0_0_0_1px_rgba(245,158,11,0.25)]"
                : paymentMethod === "cash" && isDedicated
                  ? "border-2"
                  : layout === "portal" || isDedicated
                    ? "border-white/10 bg-background/30 hover:border-amber-500/40"
                    : "border-border bg-muted/10 hover:border-amber-500/40",
            )}
            style={paymentMethod === "cash" && isDedicated ? cashSelectedStyle : undefined}
          >
            {paymentMethod === "cash" && (
              <span
                className={cn(
                  "absolute right-3 top-3 h-2 w-2 rounded-full",
                  isDedicated ? undefined : "bg-amber-500",
                )}
                style={isDedicated ? { backgroundColor: accentColor } : undefined}
              />
            )}
            <Banknote
              className={cn("w-5 h-5", !isDedicated && "text-amber-500")}
              style={isDedicated ? { color: accentColor } : undefined}
            />
            <span className="text-xs font-black uppercase tracking-widest">Dinheiro</span>
            <span className="text-[10px] text-muted-foreground font-medium leading-relaxed">
              Pague na recepção da academia
            </span>
          </button>
        </div>
      </div>

      <div
        className={cn(
          "flex items-center justify-between rounded-2xl border p-4",
          layout === "portal" || isDedicated
            ? "border-white/10 bg-background/25"
            : "border-white/10 bg-background/30",
        )}
      >
        <span className="text-sm font-medium text-muted-foreground">Total do pedido</span>
        <span
          className="text-xl font-black tabular-nums"
          style={usePrimaryAccent ? { color: accentColor } : undefined}
        >
          {formatCurrency(totalCents / 100)}
        </span>
      </div>

      <Button
        type="button"
        className={cn(
          "h-12 w-full rounded-2xl text-base font-black",
          usePrimaryAccent && "shadow-lg",
        )}
        style={usePrimaryAccent ? { backgroundColor: accentColor } : undefined}
        disabled={isSubmitting || checkoutDisabled || totalCents <= 0}
        onClick={() => void checkout()}
      >
        {isSubmitting || checkoutDisabled ? (
          <>
            <Loader2 className="mr-2 h-5 w-5 animate-spin" />
            Processando…
          </>
        ) : (
          <>
            {paymentMethod === "pix" ? "Pagar com Pix" : "Reservar e pagar em dinheiro"}
            <ArrowRight className="ml-2 h-5 w-5" />
          </>
        )}
      </Button>

      <p className="text-xs text-muted-foreground leading-relaxed">
        Retirada na academia. Em dinheiro, o pedido fica <strong>pendente</strong> até a recepção
        aprovar.
      </p>
    </>
  );

  const checkoutSectionTitle =
    !showSectionTitle || layout === "portal"
      ? null
      : checkoutPhase === "payment"
        ? "Forma de pagamento"
        : "Finalizar pedido";

  const innerContent = (
    <>
      {checkoutPhase === "buyer" && (
        <>
          {buyerSection}
          <div className="space-y-2 pt-1">
            <Button
              type="button"
              className={cn(
                "h-12 w-full rounded-2xl text-base font-black transition-all",
                layout === "portal" && canContinueFromBuyer && "shadow-lg",
              )}
              style={
                layout === "portal" && canContinueFromBuyer
                  ? { backgroundColor: primaryColor }
                  : undefined
              }
              variant={canContinueFromBuyer ? "default" : "outline"}
              disabled={checkoutDisabled || !canContinueFromBuyer}
              onClick={continueFromBuyer}
            >
              Continuar
              <ArrowRight className="ml-2 h-5 w-5" />
            </Button>
            {!canContinueFromBuyer && (
              <p className="text-center text-xs leading-relaxed text-muted-foreground">
                {initialBuyerMode === "student"
                  ? "Busque e selecione seu nome para continuar."
                  : "Preencha nome, e-mail e telefone para continuar."}
              </p>
            )}
          </div>
        </>
      )}

      {checkoutPhase === "payment" && paymentSection}

      {checkoutPhase === "full" && (
        <div className="space-y-4">
          {buyerSection}
          {paymentSection}
        </div>
      )}
    </>
  );

  return (
    <div className="space-y-5">
      {checkoutSectionTitle && (
        <h2 className="text-sm font-black uppercase tracking-widest text-muted-foreground">
          {checkoutSectionTitle}
        </h2>
      )}

      {isDedicated ? (
        <div className="rounded-2xl border border-white/10 bg-background/40 p-5 space-y-4">
          {innerContent}
        </div>
      ) : checkoutPhase === "full" ? (
        <div className="rounded-2xl border border-white/10 bg-background/40 p-5 space-y-4">
          {innerContent}
        </div>
      ) : (
        innerContent
      )}
    </div>
  );
}
