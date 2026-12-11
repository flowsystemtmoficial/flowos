import { useQuery } from "convex/react";
import { Link } from "wouter";
import { motion } from "framer-motion";
import { Car, Users, Wallet, Package, TrendingUp } from "lucide-react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { HomePageShell, HomeHero } from "@/components/home";
import { getTimeGreeting, formatAgencyCtSubtitle } from "@/lib/homeDisplay";
import { PLATFORM_NAME } from "@/lib/platform";
import { StatCard } from "@/components/ui/stat-card";
import { Skeleton } from "@/components/ui/skeleton";
import { financeRoutes } from "@/lib/financeRoutes";
import { vehicleRoutes } from "@/lib/vehicleRoutes";
import { cn } from "@/lib/utils";

const QUICK_LINKS = [
  {
    href: vehicleRoutes.carros,
    label: "Veículos",
    description: "Estoque, custos e vendas",
    icon: Car,
    accent: "border-primary/30 hover:border-primary/50",
  },
  {
    href: "/clientes",
    label: "Clientes",
    description: "Cadastro e contratos",
    icon: Users,
    accent: "border-blue-500/30 hover:border-blue-500/50",
  },
  {
    href: financeRoutes.visaoGeral,
    label: "Financeiro",
    description: "Lucro, parcelas e fluxo de caixa",
    icon: Wallet,
    accent: "border-emerald-500/30 hover:border-emerald-500/50",
  },
] as const;

function QuickLinkCard({
  href,
  label,
  description,
  icon: Icon,
  accent,
}: (typeof QUICK_LINKS)[number]) {
  return (
    <Link href={href}>
      <motion.div
        whileHover={{ scale: 1.01 }}
        whileTap={{ scale: 0.99 }}
        className={cn(
          "rounded-2xl border bg-card p-5 cursor-pointer transition-colors card-accent-top",
          accent,
        )}
      >
        <div className="flex items-start gap-3">
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-muted/40 border border-white/5">
            <Icon className="w-5 h-5 text-primary" />
          </div>
          <div>
            <p className="font-semibold">{label}</p>
            <p className="text-sm text-muted-foreground mt-0.5">{description}</p>
          </div>
        </div>
      </motion.div>
    </Link>
  );
}

export default function Dashboard() {
  const { token, user } = useAuth();
  const { myCT } = useCt();

  const summary = useQuery(
    api.finance.getOperationalSummary,
    token ? { token } : "skip",
  );

  const loading = summary === undefined;

  return (
    <HomePageShell>
      <HomeHero
        greeting={getTimeGreeting()}
        userName={user?.name?.split(" ")[0] ?? ""}
        subtitle={formatAgencyCtSubtitle(myCT?.name ?? PLATFORM_NAME)}
        primaryColor={myCT?.primaryColor}
        backgroundImageUrl={myCT?.dashboardBannerBackgroundUrl}
      />

      <section className="space-y-3">
        <h2 className="font-medium">Resumo operacional</h2>
        {loading ? (
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
            {Array.from({ length: 4 }).map((_, i) => (
              <Skeleton key={i} className="h-24 rounded-xl" />
            ))}
          </div>
        ) : (
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
            <StatCard
              label="Veículos"
              value={String(summary.vehiclesTotal)}
              sub="Total cadastrados"
              icon={Car}
            />
            <StatCard
              label="Em estoque"
              value={String(summary.vehiclesInStock)}
              sub="Disponíveis para venda"
              icon={Package}
            />
            <StatCard
              label="Vendidos"
              value={String(summary.vehiclesSold)}
              sub="Histórico de vendas"
              icon={TrendingUp}
            />
            <StatCard
              label="Clientes"
              value={String(summary.clientsTotal)}
              sub="Cadastrados na agência"
              icon={Users}
            />
          </div>
        )}
      </section>

      <section className="space-y-3">
        <h2 className="font-medium">Acesso rápido</h2>
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
          {QUICK_LINKS.map((link) => (
            <QuickLinkCard key={link.href} {...link} />
          ))}
        </div>
      </section>
    </HomePageShell>
  );
}
