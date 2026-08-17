import type { ReactNode } from "react";
import { Header } from "@/components/landing/Header";
import { Footer } from "@/components/landing/Footer";
import { Skeleton } from "@/components/ui/skeleton";
import { ModuleNotEnabled } from "@/components/ModuleNotEnabled";
import { PublicStoreNavCart } from "@/components/store/PublicStoreNavCart";
import { PublicStoreCartProvider } from "@/hooks/use-public-store-cart";
import type { Id } from "@convex/_generated/dataModel";

export type PublicStoreCt = {
  _id: Id<"unidades">;
  name: string;
  logo?: string;
  storeEnabled?: boolean;
  eventsEnabled?: boolean;
  primaryColor?: string;
};

type PublicStorePageShellProps = {
  unidade: PublicStoreCt | null | undefined;
  children: ReactNode;
  hero?: ReactNode;
  showFooter?: boolean;
};

export function PublicStorePageShell({
  unidade,
  children,
  hero,
  showFooter = true,
}: PublicStorePageShellProps) {
  if (unidade === undefined) {
    return (
      <div className="min-h-screen bg-background">
        <Header />
        <main className="container mx-auto px-6 pt-32 pb-20 space-y-6">
          <Skeleton className="h-10 w-64" />
          <Skeleton className="h-6 w-96" />
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4 pt-6">
            {Array.from({ length: 6 }).map((_, i) => (
              <Skeleton key={i} className="h-28 rounded-2xl" />
            ))}
          </div>
        </main>
      </div>
    );
  }

  if (unidade === null) {
    return (
      <div className="min-h-screen bg-background grid place-items-center px-6">
        <div className="text-center space-y-3 max-w-md">
          <h1 className="font-display text-3xl uppercase">Unidade não encontrado</h1>
          <p className="text-muted-foreground">
            O endereço acessado não corresponde a nenhum Unidade ativo.
          </p>
        </div>
      </div>
    );
  }

  if (!unidade.storeEnabled) {
    return (
      <div className="min-h-screen bg-background flex flex-col">
        <Header
          ctName={unidade.name}
          logoUrl={unidade.logo}
          showEventsLink={!!unidade.eventsEnabled}
          showStoreLink={!!unidade.storeEnabled}
        />
        <main className="flex-1">
          <ModuleNotEnabled moduleLabel="loja" />
        </main>
        <Footer ctName={unidade.name} logoUrl={unidade.logo} />
      </div>
    );
  }

  return (
    <PublicStoreCartProvider ctId={unidade._id}>
      <div className="min-h-screen bg-background selection:bg-primary/30 flex flex-col overflow-x-hidden">
        <Header
          ctName={unidade.name}
          logoUrl={unidade.logo}
          showEventsLink={!!unidade.eventsEnabled}
          showStoreLink
          trailingActions={
            <PublicStoreNavCart
              ctId={unidade._id}
              primaryColor={unidade.primaryColor?.trim() || "#f97316"}
            />
          }
        />
        {hero}
        <main className="flex-1">{children}</main>
        {showFooter ? <Footer ctName={unidade.name} logoUrl={unidade.logo} /> : null}
      </div>
    </PublicStoreCartProvider>
  );
}
