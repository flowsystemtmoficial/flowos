import { Link } from "wouter";
import { ShoppingCart } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useStoreCartOptional } from "@/hooks/use-store-cart";
import { STUDENT_STORE_ROUTES } from "@/lib/storeRoutes";
import { cn } from "@/lib/utils";

type StoreHeaderCartButtonProps = {
  className?: string;
};

export function StoreHeaderCartButton({ className }: StoreHeaderCartButtonProps) {
  const storeCart = useStoreCartOptional();
  const cartCount = storeCart?.itemCount ?? 0;

  return (
    <Link href={STUDENT_STORE_ROUTES.cart}>
      <Button
        variant="ghost"
        size="icon"
        className={cn(
          "relative text-foreground hover:text-foreground hover:bg-accent/60",
          className,
        )}
        aria-label={
          cartCount > 0 ? `Carrinho, ${cartCount} item${cartCount !== 1 ? "s" : ""}` : "Carrinho"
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
  );
}
