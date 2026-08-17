import { useEffect, useMemo, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { ArrowRight, Banknote, CheckCircle2, Loader2, Minus, Plus, QrCode } from "lucide-react";
import { Link, useLocation } from "wouter";
import { Button } from "@/components/ui/button";
import { ProductImageGallery } from "@/components/store/ProductImageGallery";
import { useStoreCart } from "@/hooks/use-store-cart";
import { STUDENT_STORE_ROUTES } from "@/lib/storeRoutes";
import { cn, formatCurrency } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";

type PaymentMethod = "pix" | "cash";

type StudentStoreCartProps = {
  ctId: Id<"unidades">;
  token: string;
  buyerStudentId: Id<"members">;
  buyerName: string;
  buyerEmail: string;
  buyerPhone: string;
};

export function StudentStoreCart({
  ctId,
  token,
  buyerStudentId,
  buyerName,
  buyerEmail,
  buyerPhone,
}: StudentStoreCartProps) {
  const { toast } = useToast();
  const [, setLocation] = useLocation();
  const products = useQuery(api.store.listPublicProducts, { ctId });
  const createOrder = useMutation(api.store.createOrder);
  const createCashOrder = useMutation(api.store.createCashOrder);
  const { cart, setCart, clearCart } = useStoreCart();
  const [paymentMethod, setPaymentMethod] = useState<PaymentMethod>("pix");
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [orderComplete, setOrderComplete] = useState(false);
  const [orderTotal, setOrderTotal] = useState<number | null>(null);

  const cartLines = useMemo(() => {
    return Object.entries(cart)
      .filter(([, entry]) => entry.qty > 0)
      .map(([productId, entry]) => ({ productId, ...entry }));
  }, [cart]);

  const totalCents = useMemo(
    () => cartLines.reduce((acc, line) => acc + line.priceCents * line.qty, 0),
    [cartLines],
  );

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

  const productById = useMemo(() => {
    const map = new Map<string, NonNullable<typeof products>[number]>();
    for (const p of products ?? []) {
      map.set(p._id, p);
    }
    return map;
  }, [products]);

  const setQty = (productId: string, qty: number, priceCents: number) => {
    setCart((prev) => {
      const next = { ...prev };
      if (qty <= 0) delete next[productId];
      else next[productId] = { qty, priceCents };
      return next;
    });
  };

  const handleCheckout = async () => {
    if (cartLines.length === 0) {
      toast({
        variant: "destructive",
        title: "Carrinho vazio",
        description: "Adicione pelo menos 1 item.",
      });
      return;
    }

    if (!buyerName.trim() || !buyerEmail.trim() || !buyerPhone.trim()) {
      toast({
        variant: "destructive",
        title: "Dados incompletos",
        description: "Atualize seu cadastro na recepção para finalizar o pedido.",
      });
      return;
    }

    if (paymentMethod === "pix" && !pixAvailable) {
      toast({
        variant: "destructive",
        title: "Pix indisponível",
        description:
          pixPreview?.pixError ?? "Pix ainda não está configurado. Escolha pagamento em dinheiro.",
      });
      return;
    }

    setIsSubmitting(true);
    try {
      const items = cartLines.map((line) => ({
        productId: line.productId as Id<"storeProducts">,
        qty: line.qty,
      }));

      if (paymentMethod === "cash") {
        const result = await createCashOrder({
          ctId,
          guest: {
            name: buyerName.trim(),
            email: buyerEmail.trim(),
            phone: buyerPhone.trim(),
          },
          buyerStudentId,
          items,
        });

        const total =
          "expectedAmount" in result && result.expectedAmount != null
            ? result.expectedAmount
            : totalAmount;

        clearCart();
        setOrderTotal(total);
        setOrderComplete(true);
        return;
      }

      const result = await createOrder({
        token,
        ctId,
        items,
      });

      clearCart();
      setLocation(STUDENT_STORE_ROUTES.payment(result.orderId));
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

  if (orderComplete) {
    return (
      <div className="flex flex-col items-center gap-4 py-8 text-center">
        <CheckCircle2 className="h-14 w-14 text-emerald-500" />
        <div className="space-y-2 max-w-sm">
          <p className="font-bold text-foreground">Pedido registrado!</p>
          <p className="text-sm text-muted-foreground leading-relaxed">
            Seu pedido
            {orderTotal != null ? (
              <>
                {" "}
                no valor de{" "}
                <strong className="text-foreground">{formatCurrency(orderTotal)}</strong>
              </>
            ) : null}{" "}
            foi registrado. Dirija-se à recepção para pagar em dinheiro e retirar os itens.
          </p>
          <p className="text-xs text-muted-foreground">
            O pedido fica <strong>pendente</strong> até a academia confirmar o pagamento.
          </p>
        </div>
        <Link href={STUDENT_STORE_ROUTES.catalog}>
          <Button className="mt-2">Continuar comprando</Button>
        </Link>
      </div>
    );
  }

  if (cartLines.length === 0) {
    return (
      <div className="rounded-xl border border-dashed border-border bg-muted/20 p-8 text-center space-y-4">
        <p className="font-medium text-foreground">Seu carrinho está vazio.</p>
        <Link href={STUDENT_STORE_ROUTES.catalog}>
          <Button>Ver produtos</Button>
        </Link>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <div className="space-y-3">
        {cartLines.map((line) => {
          const product = productById.get(line.productId);
          const stock = Number(product?.stockQty ?? 0);
          const atLimit = Number.isFinite(stock) && line.qty >= stock;

          return (
            <div
              key={line.productId}
              className="flex gap-3 rounded-xl border border-border bg-card p-3"
            >
              <div className="w-20 shrink-0">
                {product ? (
                  <ProductImageGallery
                    name={product.name}
                    imageUrls={product.imageUrls}
                    imageUrl={product.imageUrl}
                    aspectClass="aspect-square"
                    showThumbnails={false}
                    compactControls
                    className="rounded-lg overflow-hidden"
                  />
                ) : (
                  <div className="aspect-square rounded-lg bg-muted" />
                )}
              </div>

              <div className="flex-1 min-w-0 space-y-2">
                <p className="font-medium text-sm truncate">{product?.name ?? "Produto"}</p>
                <p className="text-sm font-bold text-destructive tabular-nums">
                  {formatCurrency(line.priceCents / 100)}
                </p>

                <div className="inline-flex items-center gap-2 rounded-lg border border-border bg-muted/30 px-2 py-1">
                  <Button
                    type="button"
                    variant="ghost"
                    size="sm"
                    className="h-7 w-7 p-0"
                    onClick={() => setQty(line.productId, line.qty - 1, line.priceCents)}
                  >
                    <Minus className="h-3.5 w-3.5" />
                  </Button>
                  <span className="w-6 text-center text-sm font-bold tabular-nums">{line.qty}</span>
                  <Button
                    type="button"
                    variant="ghost"
                    size="sm"
                    className="h-7 w-7 p-0"
                    disabled={atLimit}
                    onClick={() => setQty(line.productId, line.qty + 1, line.priceCents)}
                  >
                    <Plus className="h-3.5 w-3.5" />
                  </Button>
                </div>
              </div>
            </div>
          );
        })}
      </div>

      <div className="rounded-xl border border-border bg-muted/20 p-4 space-y-4">
        <div className="flex items-center justify-between">
          <span className="text-sm text-muted-foreground">Total do pedido</span>
          <span className="text-xl font-black tabular-nums text-foreground">
            {formatCurrency(totalAmount)}
          </span>
        </div>

        <div className="space-y-2">
          <p className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
            Forma de pagamento
          </p>
          <div className="grid grid-cols-2 gap-3">
            <button
              type="button"
              disabled={!pixAvailable}
              onClick={() => setPaymentMethod("pix")}
              className={cn(
                "relative flex flex-col items-start gap-2 rounded-xl border-2 p-3 text-left transition-all",
                !pixAvailable && "cursor-not-allowed opacity-50",
                paymentMethod === "pix"
                  ? "border-blue-500/80 bg-blue-500/10"
                  : "border-border bg-card hover:border-blue-500/40",
              )}
            >
              {paymentMethod === "pix" && (
                <span className="absolute right-2 top-2 h-2 w-2 rounded-full bg-blue-500" />
              )}
              <QrCode className="h-5 w-5 text-blue-500" />
              <span className="text-xs font-bold">Pix</span>
              <span className="text-[10px] text-muted-foreground leading-relaxed">
                Pague agora com QR Code
              </span>
            </button>

            <button
              type="button"
              onClick={() => setPaymentMethod("cash")}
              className={cn(
                "relative flex flex-col items-start gap-2 rounded-xl border-2 p-3 text-left transition-all",
                paymentMethod === "cash"
                  ? "border-amber-500/80 bg-amber-500/10"
                  : "border-border bg-card hover:border-amber-500/40",
              )}
            >
              {paymentMethod === "cash" && (
                <span className="absolute right-2 top-2 h-2 w-2 rounded-full bg-amber-500" />
              )}
              <Banknote className="h-5 w-5 text-amber-500" />
              <span className="text-xs font-bold">Dinheiro</span>
              <span className="text-[10px] text-muted-foreground leading-relaxed">
                Pague na recepção da academia
              </span>
            </button>
          </div>

          {!pixAvailable && pixPreview?.pixError && (
            <p className="text-xs text-muted-foreground leading-relaxed">{pixPreview.pixError}</p>
          )}
        </div>

        <Button
          type="button"
          className="h-12 w-full rounded-xl text-base font-bold"
          disabled={isSubmitting}
          onClick={() => void handleCheckout()}
        >
          {isSubmitting ? (
            <>
              <Loader2 className="mr-2 h-5 w-5 animate-spin" />
              Processando…
            </>
          ) : paymentMethod === "pix" ? (
            <>
              Pagar com Pix
              <ArrowRight className="ml-2 h-5 w-5" />
            </>
          ) : (
            <>
              Reservar e pagar em dinheiro
              <ArrowRight className="ml-2 h-5 w-5" />
            </>
          )}
        </Button>
      </div>
    </div>
  );
}
