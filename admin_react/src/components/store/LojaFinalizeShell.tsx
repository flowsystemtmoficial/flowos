import type { ReactNode } from "react";
import { Link } from "wouter";
import { ArrowLeft } from "lucide-react";
import { Header } from "@/components/landing/Header";
import { Footer } from "@/components/landing/Footer";
import { Skeleton } from "@/components/ui/skeleton";
import { ModuleNotEnabled } from "@/components/ModuleNotEnabled";
import { PublicStoreNavCart } from "@/components/store/PublicStoreNavCart";
import { PublicStoreCartProvider } from "@/hooks/use-public-store-cart";
import type { Id } from "@convex/_generated/dataModel";

type CtMinimal = {
  _id: Id<"unidades">;
  name: string;
  logo?: string;
  storeEnabled?: boolean;
  eventsEnabled?: boolean;
  primaryColor?: string;
};

interface LojaFinalizeShellProps {
  unidade: CtMinimal | null | undefined;
  backHref?: string;
  backLabel?: string;
  title?: string;
  subtitle?: string;
  children: ReactNode;
  loading?: boolean;
  maxWidthClass?: string;
}

export function LojaFinalizeShell({
  unidade,
  backHref = "/loja",
  backLabel = "Loja",
  title = "Finalizar pedido",
  subtitle,
  children,
  loading = false,
  maxWidthClass = "max-w-md",
}: LojaFinalizeShellProps) {
  const navCart =
    unidade && unidade.storeEnabled ? (
      <PublicStoreNavCart
        ctId={unidade._id}
        primaryColor={unidade.primaryColor?.trim() || "#f97316"}
      />
    ) : null;

  const headerProps = {
    ctName: unidade?.name,
    logoUrl: unidade?.logo,
    showEventsLink: !!unidade?.eventsEnabled,
    showStoreLink: !!unidade?.storeEnabled,
    trailingActions: navCart,
  };

  if (unidade === undefined || loading) {
    const loadingBody = (
      <div className="min-h-screen bg-background">
        <Header {...headerProps} />
        <main className={`container mx-auto px-4 pt-28 pb-16 ${maxWidthClass}`}>
          <Skeleton className="h-8 w-48 mb-6" />
          <Skeleton className="h-96 rounded-2xl" />
        </main>
      </div>
    );

    if (unidade?._id && unidade.storeEnabled) {
      return <PublicStoreCartProvider ctId={unidade._id}>{loadingBody}</PublicStoreCartProvider>;
    }

    return loadingBody;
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
        <Header {...headerProps} />

        <main className="flex-1">
          <section className={`container mx-auto px-4 pt-28 pb-10 ${maxWidthClass}`}>
            <Link href={backHref}>
              <span className="inline-flex items-center gap-2 text-xs font-bold uppercase tracking-widest text-muted-foreground hover:text-primary transition-colors cursor-pointer">
                <ArrowLeft className="w-3.5 h-3.5" />
                {backLabel}
              </span>
            </Link>

            <h1 className="font-display text-2xl sm:text-3xl mt-5 uppercase tracking-wide">
              {title}
            </h1>
            {subtitle && (
              <p className="mt-2 text-sm text-muted-foreground leading-relaxed">{subtitle}</p>
            )}

            <div className="mt-6">{children}</div>
          </section>
        </main>

        <Footer ctName={unidade.name} logoUrl={unidade.logo} />
      </div>
    </PublicStoreCartProvider>
  );
}
