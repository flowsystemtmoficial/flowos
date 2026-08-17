import { lazy, Suspense } from "react";
import { Link } from "wouter";
import { HelpCircle, ShoppingCart } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useAuth } from "@/hooks/use-auth";
import { useStudentMe } from "@/hooks/use-student-me";
import { useStoreCartOptional } from "@/hooks/use-store-cart";
import { STUDENT_STORE_ROUTES } from "@/lib/storeRoutes";
import { getFightFlowSupportHref } from "@/lib/fightflowSupport";
import { cn } from "@/lib/utils";

const NotificationBellLink = lazy(() =>
  import("@/components/NotificationCenter").then((m) => ({
    default: m.NotificationBellLink,
  })),
);

export function MobileTopBarActions() {
  const { user, token } = useAuth();
  const studentMe = useStudentMe(token);
  const storeCart = useStoreCartOptional();

  const showCart = user?.role === "user" && Boolean(studentMe?.unidade?.storeEnabled);
  const cartCount = storeCart?.itemCount ?? 0;
  const cartHref = cartCount > 0 ? STUDENT_STORE_ROUTES.cart : STUDENT_STORE_ROUTES.catalog;
  const supportHref = getFightFlowSupportHref();

  return (
    <div className="flex items-center gap-1 shrink-0">
      {showCart && (
        <Link href={cartHref}>
          <Button
            variant="ghost"
            size="icon"
            className="relative text-foreground hover:text-foreground hover:bg-accent/60"
            aria-label={
              cartCount > 0
                ? `Loja, ${cartCount} item${cartCount !== 1 ? "s" : ""} no carrinho`
                : "Loja"
            }
          >
            <ShoppingCart className="w-5 h-5" strokeWidth={1.75} />
            {cartCount > 0 && (
              <span
                className={cn(
                  "absolute -top-0.5 -right-0.5 min-w-[16px] h-4 px-1 rounded-full",
                  "bg-destructive text-[10px] font-bold text-destructive-foreground",
                  "flex items-center justify-center",
                )}
              >
                {cartCount > 9 ? "9+" : cartCount}
              </span>
            )}
          </Button>
        </Link>
      )}

      {supportHref && (
        <Button
          variant="ghost"
          size="icon"
          className="text-foreground hover:text-foreground hover:bg-accent/60"
          asChild
        >
          <a
            href={supportHref}
            target="_blank"
            rel="noopener noreferrer"
            aria-label="Suporte Fight Flow"
          >
            <HelpCircle className="w-5 h-5" strokeWidth={1.75} />
          </a>
        </Button>
      )}

      <Suspense fallback={null}>
        <NotificationBellLink />
      </Suspense>
    </div>
  );
}
