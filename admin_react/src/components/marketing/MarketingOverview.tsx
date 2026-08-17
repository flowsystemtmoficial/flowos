import { Link } from "wouter";
import { motion } from "framer-motion";
import {
  ArrowUpRight,
  Award,
  CreditCard,
  Globe,
  Image,
  PlayCircle,
  Sparkles,
  Star,
  Youtube,
} from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { cn, formatCurrency } from "@/lib/utils";
import { MARKETING_ROUTES } from "@/lib/marketingRoutes";
import { useMarketingOverview } from "@/components/marketing/useMarketingOverview";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { Skeleton } from "@/components/ui/skeleton";
import { LandingImage } from "@/components/landing/LandingImage";

interface MarketingOverviewProps {
  siteEnabled: boolean;
  sponsorsEnabled: boolean;
}

function BentoCard({
  href,
  className,
  children,
}: {
  href: string;
  className?: string;
  children: React.ReactNode;
}) {
  return (
    <Link href={href}>
      <div
        className={cn(
          "group relative rounded-2xl border border-card-border bg-card/60 p-4 md:p-5",
          "hover:bg-card/80 hover:border-primary/25 transition-all duration-300 card-accent-top cursor-pointer h-full",
          className,
        )}
      >
        {children}
        <ArrowUpRight className="absolute top-4 right-4 w-4 h-4 text-muted-foreground opacity-60 md:opacity-0 md:group-hover:opacity-100 transition-opacity" />
      </div>
    </Link>
  );
}

export function MarketingOverview({ siteEnabled, sponsorsEnabled }: MarketingOverviewProps) {
  const { token } = useAuth();
  const { myCT } = useCt();
  const overview = useMarketingOverview(token, "overview");
  const { stats, previews, siteHealthScore } = overview;

  if (overview.isLoading) {
    return (
      <div className="pb-8 space-y-6">
        <Skeleton className="hidden md:block h-40 w-full rounded-2xl" />
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <Skeleton className="h-48 w-full rounded-2xl" />
          <Skeleton className="h-48 w-full rounded-2xl" />
          <Skeleton className="h-36 w-full rounded-2xl" />
          <Skeleton className="h-36 w-full rounded-2xl" />
        </div>
      </div>
    );
  }

  const healthColor =
    siteHealthScore >= 80
      ? "from-emerald-500 to-green-400"
      : siteHealthScore >= 50
        ? "from-amber-500 to-orange-400"
        : "from-red-500 to-orange-500";

  return (
    <div className="pb-28 md:pb-8 flex flex-col gap-5 md:gap-6 w-full">
      {/* Hero Command Center — desktop only */}
      <motion.div
        initial={{ opacity: 0, y: 8 }}
        animate={{ opacity: 1, y: 0 }}
        className="hidden md:block relative overflow-hidden rounded-2xl border border-orange-500/20 bg-gradient-to-br from-orange-500/10 via-card/80 to-violet-500/5 p-4 md:p-6"
      >
        <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_top_right,_var(--tw-gradient-stops))] from-orange-500/10 via-transparent to-transparent pointer-events-none" />
        <div className="relative flex flex-col gap-3 md:flex-row md:items-center md:justify-between md:gap-4">
          <div className="space-y-1.5 md:space-y-2 min-w-0">
            <div className="flex items-center gap-2">
              <Sparkles className="w-4 h-4 text-orange-400" />
              <span className="text-xs font-bold uppercase tracking-widest text-orange-400/90">
                Command Center
              </span>
            </div>
            <h2 className="text-lg md:text-2xl font-black text-foreground truncate">
              {myCT?.name ?? "Seu Unidade"}
            </h2>
            <p className="text-sm text-muted-foreground max-w-lg line-clamp-2">
              Gerencie site, conteúdo e patrocínios — tudo que aparece para o mundo.
            </p>
          </div>
          {siteEnabled && (
            <div className="flex flex-col gap-2 shrink-0 w-full md:w-auto md:items-end">
              <div className="flex items-center gap-3 w-full md:w-auto">
                <div className="flex-1 min-w-0 md:flex-none md:text-right">
                  <p className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
                    Saúde do site
                  </p>
                  <p className="text-2xl md:text-3xl font-black tabular-nums text-foreground">
                    {siteHealthScore}%
                  </p>
                </div>
                <div
                  className={cn(
                    "w-12 h-12 md:w-14 md:h-14 rounded-full flex items-center justify-center bg-gradient-to-br shadow-lg shrink-0",
                    healthColor,
                  )}
                >
                  <Globe className="w-5 h-5 md:w-6 md:h-6 text-white" />
                </div>
              </div>
              <div className="w-full md:w-48 h-1.5 rounded-full bg-muted/50 overflow-hidden">
                <div
                  className={cn("h-full rounded-full bg-gradient-to-r transition-all", healthColor)}
                  style={{ width: `${siteHealthScore}%` }}
                />
              </div>
            </div>
          )}
        </div>
      </motion.div>

      {/* Bento Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        {siteEnabled && (
          <>
            <BentoCard
              href={MARKETING_ROUTES.site}
              className="md:row-span-2 min-h-[180px] md:min-h-[220px]"
            >
              <div className="flex items-center gap-2 mb-3">
                <div className="p-2 icon-gradient-orange rounded-xl border border-orange-500/20">
                  <Globe className="w-4 h-4 text-orange-500" />
                </div>
                <div>
                  <p className="text-sm font-bold text-foreground">Site público</p>
                  <p className="text-xs text-muted-foreground">Editor visual</p>
                </div>
              </div>
              <div className="relative aspect-[16/10] md:aspect-video rounded-xl overflow-hidden border border-card-border bg-muted mb-3">
                {stats.heroImage ? (
                  <LandingImage
                    src={stats.heroImage}
                    alt="Hero"
                    className="w-full h-full object-cover opacity-80"
                  />
                ) : (
                  <div className="w-full h-full flex items-center justify-center text-muted-foreground text-xs">
                    Sem imagem de capa
                  </div>
                )}
                <div className="absolute inset-0 bg-gradient-to-t from-black/80 via-transparent to-transparent" />
                {stats.heroTitle && (
                  <p className="absolute bottom-3 left-3 right-3 text-sm font-bold text-white line-clamp-2">
                    {stats.heroTitle}
                  </p>
                )}
              </div>
              <p className="text-xs font-semibold text-orange-400 mt-3 group-hover:underline">
                Editar site →
              </p>
            </BentoCard>

            <BentoCard href={MARKETING_ROUTES.resultados}>
              <div className="flex items-center gap-2 mb-3">
                <div className="p-2 bg-violet-500/10 rounded-xl border border-violet-500/20">
                  <Image className="w-4 h-4 text-violet-400" />
                </div>
                <div>
                  <p className="text-sm font-bold text-foreground">Resultados</p>
                  <p className="text-xs text-muted-foreground">
                    {stats.galleryPhotos} fotos · {stats.galleryAchievements} conquistas
                  </p>
                </div>
              </div>
              {previews.galleryImages.length > 0 ? (
                <div className="hidden md:flex gap-2">
                  {previews.galleryImages.map((img, i) => (
                    <div
                      key={i}
                      className="w-16 h-16 rounded-lg overflow-hidden border border-card-border bg-muted/20"
                    >
                      <LandingImage src={img} alt="" className="w-full h-full object-cover" />
                    </div>
                  ))}
                </div>
              ) : (
                <p className="text-xs text-muted-foreground">Adicione fotos da galeria</p>
              )}
            </BentoCard>

            <BentoCard href={MARKETING_ROUTES.depoimentos}>
              <div className="flex items-center justify-between gap-2 mb-2">
                <div className="flex items-center gap-2">
                  <div className="p-2 bg-amber-500/10 rounded-xl border border-amber-500/20">
                    <Star className="w-4 h-4 text-amber-400" />
                  </div>
                  <div>
                    <p className="text-sm font-bold text-foreground">Depoimentos</p>
                    <p className="text-xs text-muted-foreground">
                      {stats.approvedTestimonials} aprovados
                    </p>
                  </div>
                </div>
                {stats.pendingTestimonials > 0 && (
                  <Badge className="bg-amber-500/15 text-amber-400 border-amber-500/30 animate-pulse">
                    {stats.pendingTestimonials} pendente
                    {stats.pendingTestimonials !== 1 ? "s" : ""}
                  </Badge>
                )}
              </div>
              <p className="text-xs text-muted-foreground">
                Modere avaliações dos alunos para exibir no site.
              </p>
            </BentoCard>

            <BentoCard href={MARKETING_ROUTES.tutoriais} className="md:col-span-2">
              <div className="flex items-center gap-2 mb-3">
                <div className="p-2 bg-blue-500/10 rounded-xl border border-blue-500/20">
                  <PlayCircle className="w-4 h-4 text-blue-400" />
                </div>
                <div>
                  <p className="text-sm font-bold text-foreground">Tutoriais</p>
                  <p className="text-xs text-muted-foreground">
                    {stats.activeTutorials} ativo{stats.activeTutorials !== 1 ? "s" : ""} no
                    autoatendimento
                  </p>
                </div>
              </div>
              {previews.activeTutorials.length > 0 ? (
                <div className="hidden md:flex gap-2 overflow-x-auto scrollbar-none pb-1">
                  {previews.activeTutorials.map((t) => (
                    <div
                      key={t._id}
                      className="flex-shrink-0 flex items-center gap-2 rounded-xl border border-card-border bg-card/50 px-3 py-2 min-w-[160px]"
                    >
                      {t.sourceType === "youtube" ? (
                        <Youtube className="w-4 h-4 text-red-400 shrink-0" />
                      ) : (
                        <PlayCircle className="w-4 h-4 text-blue-400 shrink-0" />
                      )}
                      <span className="text-xs font-medium text-foreground line-clamp-1">
                        {t.title}
                      </span>
                    </div>
                  ))}
                </div>
              ) : (
                <p className="text-xs text-muted-foreground">Nenhum tutorial cadastrado ainda.</p>
              )}
            </BentoCard>
          </>
        )}

        {sponsorsEnabled && (
          <>
            <BentoCard href={MARKETING_ROUTES.patrocinadores}>
              <div className="flex items-center gap-2 mb-3">
                <div className="p-2 bg-emerald-500/10 rounded-xl border border-emerald-500/20">
                  <Award className="w-4 h-4 text-emerald-400" />
                </div>
                <div>
                  <p className="text-sm font-bold text-foreground">Patrocinadores</p>
                  <p className="text-xs text-muted-foreground">
                    {stats.sponsorsOnSite} no site · {stats.sponsorsOnTv} no telão
                  </p>
                </div>
              </div>
              {previews.sponsorLogos.length > 0 ? (
                <div className="hidden md:flex flex-wrap gap-2">
                  {previews.sponsorLogos.map((s) => (
                    <div
                      key={s._id}
                      className="w-10 h-10 rounded-lg border border-card-border bg-muted/50 overflow-hidden flex items-center justify-center"
                    >
                      {s.logoUrl ? (
                        <img
                          src={s.logoUrl}
                          alt={s.name}
                          className="w-full h-full object-contain p-1"
                        />
                      ) : (
                        <Award className="w-4 h-4 text-muted-foreground" />
                      )}
                    </div>
                  ))}
                </div>
              ) : (
                <p className="text-xs text-muted-foreground">Cadastre logos de patrocinadores.</p>
              )}
            </BentoCard>

            <BentoCard href={MARKETING_ROUTES.planos}>
              <div className="flex items-center gap-2 mb-3">
                <div className="p-2 bg-cyan-500/10 rounded-xl border border-cyan-500/20">
                  <CreditCard className="w-4 h-4 text-cyan-400" />
                </div>
                <div>
                  <p className="text-sm font-bold text-foreground">Planos de apoio</p>
                  <p className="text-xs text-muted-foreground">
                    {stats.activePlans} ativo{stats.activePlans !== 1 ? "s" : ""}
                  </p>
                </div>
              </div>
              <div className="hidden md:flex gap-2 flex-wrap">
                {previews.activePlans.map((plan) => (
                  <div
                    key={plan._id}
                    className="rounded-xl border border-card-border bg-card/50 px-3 py-2 min-w-[100px]"
                  >
                    <p className="text-xs font-bold text-foreground truncate">{plan.name}</p>
                    <p className="text-lg font-black text-orange-400 tabular-nums">
                      {formatCurrency(plan.amount)}
                    </p>
                  </div>
                ))}
                {previews.activePlans.length === 0 && (
                  <p className="text-xs text-muted-foreground">Crie planos para apoiadores.</p>
                )}
              </div>
            </BentoCard>
          </>
        )}
      </div>
    </div>
  );
}
