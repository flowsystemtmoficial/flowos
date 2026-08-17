import { Check, Crown, X } from "lucide-react";
import { Fragment } from "react";
import { Badge } from "@/components/ui/badge";
import { navigateToAppFlutter } from "@/lib/appFlutterUrl";
import {
  Accordion,
  AccordionContent,
  AccordionItem,
  AccordionTrigger,
} from "@/components/ui/accordion";
import { useLocation } from "wouter";
import { FadeIn, StaggerItem } from "@/components/motion";
import { PublicSection, PublicSectionHeader, LandingCTA } from "@/components/public";
import {
  LANDING_PLANS,
  PRICING_ADDONS,
  PRICING_COMPARISON_GROUPS,
  getWhiteLabelWhatsAppHref,
  type ComparisonCell,
  type LandingPlan,
} from "@/lib/mainLandingPricing";
import { cn } from "@/lib/utils";

const PLAN_COLUMN_LABELS = {
  starter: "Starter",
  pro: "Pro",
  whiteLabel: "White-label",
} as const;

function ComparisonCellValue({ value }: { value: ComparisonCell }) {
  if (value === true) {
    return (
      <span className="inline-flex items-center justify-center text-primary">
        <Check className="h-4 w-4" strokeWidth={3} aria-hidden />
        <span className="sr-only">Incluso</span>
      </span>
    );
  }
  if (value === false) {
    return (
      <span className="inline-flex items-center justify-center text-muted-foreground/50">
        <X className="h-4 w-4" aria-hidden />
        <span className="sr-only">Não incluso</span>
      </span>
    );
  }
  return <span className="text-xs font-medium text-foreground">{value}</span>;
}

function PlanCard({
  plan,
  index,
  onCta,
}: {
  plan: LandingPlan;
  index: number;
  onCta: (plan: LandingPlan) => void;
}) {
  const isPrimaryCta = plan.highlight;
  const isOutlineCta = !plan.highlight && plan.ctaType === "login";

  return (
    <StaggerItem
      index={index}
      className={cn(
        "relative flex flex-col rounded-2xl p-6 card-surface shadow-deep card-hover-glow md:p-8",
        plan.highlight && "lg:scale-[1.02] lg:z-10",
      )}
    >
      {plan.highlight && (
        <>
          <div
            className="pointer-events-none absolute inset-0 -z-10 rounded-2xl opacity-30 blur-2xl"
            style={{ background: "var(--gradient-primary)" }}
          />
          <div className="absolute -top-3 left-1/2 inline-flex -translate-x-1/2 items-center gap-1.5 rounded-full gradient-primary px-3 py-1 text-[11px] font-bold uppercase tracking-wider text-primary-foreground shadow-glow">
            <Crown className="h-3 w-3" /> Mais Popular
          </div>
        </>
      )}

      <div className="mb-5">
        <div className="text-sm font-semibold uppercase tracking-wider text-primary">
          {plan.name}
        </div>
        <p className="mt-1 text-sm text-muted-foreground">{plan.tagline}</p>
      </div>

      <div className="mb-2 flex items-baseline gap-1">
        <span className="text-4xl font-bold tracking-tight md:text-5xl">{plan.monthlyPrice}</span>
        <span className="text-sm text-muted-foreground">/mês</span>
      </div>

      {plan.setupPrice && (
        <p className="mb-4 text-sm text-muted-foreground">
          Setup único: <span className="font-semibold text-foreground">{plan.setupPrice}</span>
        </p>
      )}

      {plan.footnote && <p className="mb-6 text-xs text-muted-foreground">{plan.footnote}</p>}

      <div className="mt-auto">
        <LandingCTA
          size="lg"
          variant={isOutlineCta ? "outline" : "default"}
          className={cn(
            "w-full rounded-xl font-bold",
            isPrimaryCta && "bg-primary text-black hover:bg-primary-hover btn-glow border-0",
            isOutlineCta && "border-border",
          )}
          onClick={() => onCta(plan)}
        >
          {plan.ctaLabel}
        </LandingCTA>
      </div>
    </StaggerItem>
  );
}

function PricingComparisonDesktop() {
  return (
    <div className="hidden overflow-x-auto lg:block">
      <table className="w-full min-w-[640px] border-collapse text-sm">
        <thead>
          <tr className="border-b border-border">
            <th className="py-4 pr-4 text-left font-semibold text-muted-foreground">Recurso</th>
            <th className="px-3 py-4 text-center font-semibold">Starter</th>
            <th className="px-3 py-4 text-center font-semibold text-primary">Pro</th>
            <th className="px-3 py-4 text-center font-semibold">White-label</th>
          </tr>
        </thead>
        <tbody>
          {PRICING_COMPARISON_GROUPS.map((group) => (
            <Fragment key={group.label}>
              <tr className="border-b border-border/50">
                <td
                  colSpan={4}
                  className="bg-muted/30 px-0 py-3 text-xs font-bold uppercase tracking-wider text-muted-foreground"
                >
                  {group.label}
                </td>
              </tr>
              {group.rows.map((row) => (
                <tr key={row.feature} className="border-b border-border/30">
                  <td className="py-3 pr-4">
                    <span className="flex items-center gap-2">
                      {row.feature}
                      {row.beta && (
                        <Badge className="border-0 bg-[var(--purple-soft)] text-[var(--purple)] text-[9px] uppercase px-1.5 py-0">
                          Beta
                        </Badge>
                      )}
                    </span>
                  </td>
                  <td className="px-3 py-3 text-center">
                    <ComparisonCellValue value={row.starter} />
                  </td>
                  <td className="px-3 py-3 text-center">
                    <ComparisonCellValue value={row.pro} />
                  </td>
                  <td className="px-3 py-3 text-center">
                    <ComparisonCellValue value={row.whiteLabel} />
                  </td>
                </tr>
              ))}
            </Fragment>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function PricingComparisonMobile() {
  return (
    <div className="lg:hidden">
      <Accordion type="multiple" className="space-y-3">
        {PRICING_COMPARISON_GROUPS.map((group) => (
          <AccordionItem
            key={group.label}
            value={group.label}
            className="overflow-hidden rounded-xl border border-border bg-card px-4"
          >
            <AccordionTrigger className="py-4 text-left text-sm font-bold hover:no-underline">
              {group.label}
            </AccordionTrigger>
            <AccordionContent className="pb-4">
              <ul className="space-y-4">
                {group.rows.map((row) => (
                  <li
                    key={row.feature}
                    className="space-y-2 border-b border-border/30 pb-3 last:border-0 last:pb-0"
                  >
                    <div className="flex items-center gap-2 text-sm font-medium">
                      {row.feature}
                      {row.beta && (
                        <Badge className="border-0 bg-[var(--purple-soft)] text-[var(--purple)] text-[9px] uppercase px-1.5 py-0">
                          Beta
                        </Badge>
                      )}
                    </div>
                    <div className="grid grid-cols-3 gap-2 text-center">
                      {(
                        [
                          ["starter", row.starter],
                          ["pro", row.pro],
                          ["whiteLabel", row.whiteLabel],
                        ] as const
                      ).map(([key, value]) => (
                        <div key={key} className="rounded-lg bg-muted/40 px-2 py-2">
                          <div className="mb-1 text-[10px] font-semibold uppercase tracking-wide text-muted-foreground">
                            {PLAN_COLUMN_LABELS[key]}
                          </div>
                          <ComparisonCellValue value={value} />
                        </div>
                      ))}
                    </div>
                  </li>
                ))}
              </ul>
            </AccordionContent>
          </AccordionItem>
        ))}
      </Accordion>
    </div>
  );
}

function PricingAddons() {
  return (
    <FadeIn delay={0.15} className="rounded-2xl border border-border bg-card/50 p-6 md:p-8">
      <h3 className="text-lg font-bold">Add-ons opcionais</h3>
      <p className="mt-1 text-sm text-muted-foreground">
        Extras para qualquer plano, conforme a necessidade do seu Unidade.
      </p>
      <ul className="mt-5 divide-y divide-border">
        {PRICING_ADDONS.map((addon) => (
          <li
            key={addon.name}
            className="flex flex-col gap-1 py-3 sm:flex-row sm:items-center sm:justify-between"
          >
            <div>
              <span className="text-sm font-medium">{addon.name}</span>
              {addon.note && <p className="text-xs text-muted-foreground">{addon.note}</p>}
            </div>
            <span className="text-sm font-semibold text-primary shrink-0">{addon.price}</span>
          </li>
        ))}
      </ul>
    </FadeIn>
  );
}

export function Pricing() {
  const [, setLocation] = useLocation();

  const handlePlanCta = (plan: LandingPlan) => {
    if (plan.ctaType === "whatsapp") {
      const href = getWhiteLabelWhatsAppHref();
      if (href) {
        window.open(href, "_blank", "noopener,noreferrer");
        return;
      }
    }
    navigateToAppFlutter();
  };

  return (
    <PublicSection id="precos" className="py-24 md:py-32">
      <PublicSectionHeader
        align="center"
        eyebrow="Preços"
        title={
          <>
            Três planos.{" "}
            <span className="text-gradient-primary">Escolha o que cabe no seu Unidade.</span>
          </>
        }
        description="14 dias grátis no Starter e Pro, sem cartão. White-label com setup único e contrato mínimo de 12 meses."
      />

      <div className="mx-auto grid max-w-6xl gap-6 lg:grid-cols-3 lg:items-stretch">
        {LANDING_PLANS.map((plan, i) => (
          <PlanCard key={plan.id} plan={plan} index={i} onCta={handlePlanCta} />
        ))}
      </div>

      <FadeIn delay={0.1} className="mx-auto mt-16 max-w-6xl">
        <h3 className="mb-6 text-center text-xl font-bold md:text-2xl">Comparativo completo</h3>
        <div className="rounded-2xl border border-border bg-card/50 p-4 md:p-6">
          <PricingComparisonDesktop />
          <PricingComparisonMobile />
        </div>
      </FadeIn>

      <div className="mx-auto mt-10 max-w-6xl">
        <PricingAddons />
      </div>
    </PublicSection>
  );
}
