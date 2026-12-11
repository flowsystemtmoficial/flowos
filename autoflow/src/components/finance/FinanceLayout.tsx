import type { ReactNode } from "react";
import { motion, AnimatePresence } from "framer-motion";
import { useLocation } from "wouter";
import {
  AlertTriangle,
  ArrowLeftRight,
  FileText,
  LayoutDashboard,
  Receipt,
} from "lucide-react";
import {
  type FinanceSection,
  financeRoutes,
  FINANCE_SECTION_LABELS,
} from "@/lib/financeRoutes";
import { cn } from "@/lib/utils";

const TAB_ITEMS: {
  id: FinanceSection;
  label: string;
  href: string;
  icon: typeof LayoutDashboard;
}[] = [
  {
    id: "visao-geral",
    label: FINANCE_SECTION_LABELS["visao-geral"],
    href: financeRoutes.visaoGeral,
    icon: LayoutDashboard,
  },
  {
    id: "parcelas",
    label: FINANCE_SECTION_LABELS.parcelas,
    href: financeRoutes.parcelas,
    icon: Receipt,
  },
  {
    id: "contratos",
    label: FINANCE_SECTION_LABELS.contratos,
    href: financeRoutes.contratos,
    icon: FileText,
  },
  {
    id: "fluxo-caixa",
    label: FINANCE_SECTION_LABELS["fluxo-caixa"],
    href: financeRoutes.fluxoCaixa,
    icon: ArrowLeftRight,
  },
  {
    id: "inadimplencia",
    label: FINANCE_SECTION_LABELS.inadimplencia,
    href: financeRoutes.inadimplencia,
    icon: AlertTriangle,
  },
];

const SECTION_DESCRIPTIONS: Record<FinanceSection, string> = {
  "visao-geral": "Investimento, lucro, recebíveis e projeções",
  parcelas: "Todas as parcelas da agência com filtros e ações",
  contratos: "Contratos de venda ativos, quitados e cancelados",
  "fluxo-caixa": "Entradas de pagamentos vs saídas de custos por mês",
  inadimplencia: "Parcelas em atraso por faixa de dias",
};

interface FinanceLayoutProps {
  activeSection: FinanceSection;
  children: ReactNode;
}

export function FinanceLayout({ activeSection, children }: FinanceLayoutProps) {
  const [, setLocation] = useLocation();

  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.35, ease: "easeOut" }}
      className="w-full min-w-0 max-w-7xl mx-auto space-y-6 md:p-8"
    >
      <div className="space-y-5">
        <div className="space-y-1.5">
          <h1 className="font-display text-2xl font-semibold tracking-tight">Financeiro</h1>
          <AnimatePresence mode="wait">
            <motion.p
              key={activeSection}
              initial={{ opacity: 0, y: 4 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -4 }}
              transition={{ duration: 0.2 }}
              className="text-muted-foreground text-sm"
            >
              {SECTION_DESCRIPTIONS[activeSection]}
            </motion.p>
          </AnimatePresence>
        </div>

        <div className="flex gap-2 overflow-x-auto pb-1 -mx-1 px-1 scrollbar-none">
          {TAB_ITEMS.map((tab) => {
            const isActive = activeSection === tab.id;

            return (
              <button
                key={tab.id}
                type="button"
                onClick={() => setLocation(tab.href)}
                aria-current={isActive ? "page" : undefined}
                className={cn(
                  "group relative flex shrink-0 items-center gap-2 rounded-xl border px-3 py-2.5 sm:px-4",
                  "transition-all duration-300 ease-out",
                  isActive
                    ? "border-primary/45 bg-primary/[0.08] shadow-[0_0_20px_-4px_rgba(255,122,0,0.25)]"
                    : "border-card-border/70 bg-card/50 hover:bg-card hover:border-white/10",
                )}
              >
                <tab.icon
                  className={cn(
                    "w-4 h-4 transition-colors",
                    isActive ? "text-primary" : "text-muted-foreground group-hover:text-foreground/80",
                  )}
                />
                <span
                  className={cn(
                    "text-xs sm:text-sm font-semibold whitespace-nowrap",
                    isActive ? "text-foreground" : "text-muted-foreground group-hover:text-foreground/90",
                  )}
                >
                  {tab.label}
                </span>
              </button>
            );
          })}
        </div>
      </div>

      {children}
    </motion.div>
  );
}
