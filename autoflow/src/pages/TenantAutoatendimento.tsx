import { Link } from "wouter";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { Loader2, LogIn } from "lucide-react";
import { Button } from "@/components/ui/button";
import { buildTenantLoginUrl } from "@/lib/urls";
import { CtPageMeta } from "@/components/CtPageMeta";

type Props = {
  slug: string;
};

export default function TenantAutoatendimento({ slug }: Props) {
  const ct = useQuery(api.cts.getBySlug, { slug, minimal: true });

  if (ct === undefined) {
    return (
      <div className="flex min-h-screen items-center justify-center">
        <Loader2 className="h-8 w-8 animate-spin text-primary" />
      </div>
    );
  }

  if (!ct) {
    return (
      <div className="flex min-h-screen flex-col items-center justify-center gap-4 p-6 text-center">
        <h1 className="text-xl font-semibold">Imobiliária não encontrada</h1>
        <p className="text-sm text-muted-foreground">
          Verifique se o link está correto ou entre em contato com o suporte.
        </p>
        <Link href="/login">
          <Button variant="outline">Voltar ao login</Button>
        </Link>
      </div>
    );
  }

  const loginUrl = buildTenantLoginUrl(slug);

  return (
    <>
      <CtPageMeta />
      <div className="flex min-h-screen flex-col items-center justify-center gap-6 p-6 text-center">
        {ct.logoUrl ? (
          <img src={ct.logoUrl} alt={ct.name ?? ""} className="h-16 w-auto object-contain" />
        ) : null}
        <div>
          <h1 className="text-2xl font-bold">{ct.name ?? "Portal"}</h1>
          <p className="mt-2 text-sm text-muted-foreground">
            Portal de autoatendimento. Faça login para acessar o sistema.
          </p>
        </div>
        <a href={loginUrl}>
          <Button className="gap-2">
            <LogIn className="h-4 w-4" />
            Entrar
          </Button>
        </a>
      </div>
    </>
  );
}
