import type { ReactNode } from "react";
import { motion, AnimatePresence } from "framer-motion";
import { useLocation } from "wouter";
import { Bike, Car, TrendingUp } from "lucide-react";
import {
  type VehicleSection,
  vehicleRoutes,
} from "@/lib/vehicleRoutes";
import { cn } from "@/lib/utils";

const TAB_ITEMS: {
  id: VehicleSection;
  label: string;
  href: string;
  icon: typeof Car;
}[] = [
  {
    id: "carros",
    label: "Carros",
    href: vehicleRoutes.carros,
    icon: Car,
  },
  {
    id: "motos",
    label: "Motos",
    href: vehicleRoutes.motos,
    icon: Bike,
  },
  {
    id: "vendidos",
    label: "Vendidos",
    href: vehicleRoutes.vendidos,
    icon: TrendingUp,
  },
];

const SECTION_DESCRIPTIONS: Record<VehicleSection, string> = {
  carros: "Controle de carros — compra, custos e venda",
  motos: "Controle de motos — compra, custos e venda",
  vendidos: "Histórico de vendas — motos e carros",
};

const SECTION_ACCENT: Record<
  VehicleSection,
  {
    icon: string;
    iconBg: string;
    iconBorder: string;
    activeCard: string;
    activeGlow: string;
    idleIcon: string;
  }
> = {
  carros: {
    icon: "text-primary",
    iconBg: "bg-primary/15",
    iconBorder: "border-primary/25",
    activeCard: "border-primary/45 bg-primary/[0.08]",
    activeGlow: "shadow-[0_0_24px_-4px_rgba(255,122,0,0.28)]",
    idleIcon: "text-primary/45 group-hover:text-primary/70",
  },
  motos: {
    icon: "text-amber-400",
    iconBg: "bg-amber-500/12",
    iconBorder: "border-amber-500/25",
    activeCard: "border-amber-500/40 bg-amber-500/[0.07]",
    activeGlow: "shadow-[0_0_24px_-4px_rgba(251,191,36,0.25)]",
    idleIcon: "text-amber-400/45 group-hover:text-amber-400/75",
  },
  vendidos: {
    icon: "text-emerald-400",
    iconBg: "bg-emerald-500/12",
    iconBorder: "border-emerald-500/25",
    activeCard: "border-emerald-500/40 bg-emerald-500/[0.07]",
    activeGlow: "shadow-[0_0_24px_-4px_rgba(52,211,153,0.22)]",
    idleIcon: "text-emerald-400/45 group-hover:text-emerald-400/75",
  },
};

interface VehiclesLayoutProps {
  activeSection: VehicleSection;
  children: ReactNode;
}

export function VehiclesLayout({
  activeSection,
  children,
}: VehiclesLayoutProps) {
  const [, setLocation] = useLocation();

  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.35, ease: "easeOut" }}
      className="w-full min-w-0 max-w-5xl mx-auto space-y-6 md:p-8"
    >
      <div className="space-y-5">
        <div className="space-y-1.5">
          <h1 className="font-display text-2xl font-semibold tracking-tight">Veículos</h1>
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

        <div className="grid grid-cols-3 gap-2.5 sm:gap-3">
          {TAB_ITEMS.map((tab) => {
            const isActive = activeSection === tab.id;
            const accent = SECTION_ACCENT[tab.id];

            return (
              <button
                key={tab.id}
                type="button"
                onClick={() => setLocation(tab.href)}
                aria-current={isActive ? "page" : undefined}
                className={cn(
                  "group relative flex flex-col items-center justify-center gap-2.5",
                  "rounded-2xl border px-2 py-4 sm:px-3 sm:py-5",
                  "transition-all duration-300 ease-out overflow-hidden",
                  "bg-card/50 border-card-border/70",
                  isActive
                    ? cn(accent.activeCard, accent.activeGlow, "scale-[1.02]")
                    : "hover:bg-card hover:border-white/10 hover:shadow-md hover:scale-[1.01]",
                )}
              >
                {isActive && (
                  <motion.div
                    layoutId="vehicle-section-highlight"
                    className={cn(
                      "absolute inset-0 rounded-2xl pointer-events-none",
                      tab.id === "carros" && "bg-gradient-to-b from-primary/10 via-transparent to-transparent",
                      tab.id === "motos" && "bg-gradient-to-b from-amber-500/10 via-transparent to-transparent",
                      tab.id === "vendidos" && "bg-gradient-to-b from-emerald-500/10 via-transparent to-transparent",
                    )}
                    transition={{ type: "spring", bounce: 0.2, duration: 0.5 }}
                  />
                )}

                <div
                  className={cn(
                    "relative flex h-10 w-10 sm:h-11 sm:w-11 items-center justify-center rounded-xl border transition-all duration-300",
                    isActive
                      ? cn(accent.iconBg, accent.iconBorder, "scale-110")
                      : "bg-muted/25 border-white/5 group-hover:bg-muted/40",
                  )}
                >
                  <tab.icon
                    className={cn(
                      "w-[18px] h-[18px] sm:w-5 sm:h-5 transition-colors duration-300",
                      isActive ? accent.icon : accent.idleIcon,
                    )}
                  />
                </div>

                <div className="relative text-center min-w-0">
                  <p
                    className={cn(
                      "font-bold text-xs sm:text-sm tracking-tight transition-colors duration-300",
                      isActive ? "text-foreground" : "text-muted-foreground group-hover:text-foreground/90",
                    )}
                  >
                    {tab.label}
                  </p>
                </div>

                {isActive && (
                  <motion.div
                    layoutId="vehicle-section-indicator"
                    className={cn(
                      "absolute bottom-0 left-1/2 -translate-x-1/2 h-0.5 w-8 rounded-full",
                      tab.id === "carros" && "bg-primary",
                      tab.id === "motos" && "bg-amber-400",
                      tab.id === "vendidos" && "bg-emerald-400",
                    )}
                    transition={{ type: "spring", bounce: 0.25, duration: 0.45 }}
                  />
                )}
              </button>
            );
          })}
        </div>
      </div>

      {children}
    </motion.div>
  );
}
