import type { ReactNode } from "react";
import { ShoppingBag } from "lucide-react";
import { useCt } from "@/hooks/use-ct-context";
import { ModuleShell } from "@/components/layout/ModuleShell";

interface StoreShellProps {
  children: ReactNode;
}

export function StoreShell({ children }: StoreShellProps) {
  const { myCT } = useCt();

  return (
    <ModuleShell
      title="Loja"
      icon={ShoppingBag}
      subtitle={
        myCT ? (
          <>
            Loja de <span className="font-semibold text-foreground">{myCT.name}</span> — produtos,
            pedidos e vendas integradas à academia.
          </>
        ) : (
          "Produtos, pedidos e vendas integradas à academia."
        )
      }
      hideHeaderOnMobile
      className="[&_h1]:text-lg md:[&_h1]:text-2xl [&_h1]:gap-2"
      contentClassName="md:pb-6"
    >
      {children}
    </ModuleShell>
  );
}
