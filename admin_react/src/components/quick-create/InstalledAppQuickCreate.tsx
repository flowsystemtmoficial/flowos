import {
  Award,
  CalendarDays,
  CreditCard,
  GraduationCap,
  Layers,
  PlayCircle,
  Plus,
  ShoppingBag,
  Tag,
  Ticket,
  UserPlus,
} from "lucide-react";
import { useLocation } from "wouter";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import type { MobileNavDensity } from "@/lib/mobile-nav-config";
import { ACADEMIA_ROUTES } from "@/lib/academiaRoutes";
import { FINANCE_ROUTES } from "@/lib/financeRoutes";
import { MEMBERS_ROUTES } from "@/lib/membersRoutes";
import { MARKETING_ROUTES } from "@/lib/marketingRoutes";
import { STORE_ROUTES } from "@/lib/storeRoutes";
import { cn } from "@/lib/utils";
import { hapticMedium } from "@/lib/haptics";
import { useCt } from "@/hooks/use-ct-context";

const DENSITY_STYLES: Record<MobileNavDensity, { iconPadding: string; iconSize: string }> = {
  comfortable: { iconPadding: "p-3", iconSize: "w-7 h-7" },
  compact: { iconPadding: "p-2.5", iconSize: "w-6 h-6" },
  dense: { iconPadding: "p-2", iconSize: "w-5 h-5" },
};

type InstalledAppQuickCreateProps = {
  variant: "mobile-nav" | "fab" | "floating-orange";
  density?: MobileNavDensity;
  menuOpen: boolean;
  onMenuOpenChange: (open: boolean) => void;
};

export function InstalledAppQuickCreate({
  variant,
  density = "comfortable",
  menuOpen,
  onMenuOpenChange,
}: InstalledAppQuickCreateProps) {
  const [, setLocation] = useLocation();
  const { betaFlags } = useCt();
  const siteEnabled = betaFlags?.siteEnabled ?? false;
  const sponsorsEnabled = betaFlags?.sponsorsEnabled ?? true;
  const showMarketingQuickCreate = siteEnabled || sponsorsEnabled;

  const handleOpenStudent = () => {
    void hapticMedium();
    onMenuOpenChange(false);
    setLocation(MEMBERS_ROUTES.alunoNovo);
  };

  const handleOpenInstructor = () => {
    void hapticMedium();
    onMenuOpenChange(false);
    setLocation(MEMBERS_ROUTES.instrutorNovo);
  };

  const handleOpenTurma = () => {
    void hapticMedium();
    onMenuOpenChange(false);
    setLocation(ACADEMIA_ROUTES.turmaNovo);
  };

  const handleOpenModalidade = () => {
    void hapticMedium();
    onMenuOpenChange(false);
    setLocation(ACADEMIA_ROUTES.modalityNovo);
  };

  const handleOpenPlano = () => {
    void hapticMedium();
    onMenuOpenChange(false);
    setLocation(FINANCE_ROUTES.planoNovo);
  };

  const handleOpenCupom = () => {
    void hapticMedium();
    onMenuOpenChange(false);
    setLocation(FINANCE_ROUTES.cupomNovo);
  };

  const handleOpenProduto = () => {
    void hapticMedium();
    onMenuOpenChange(false);
    setLocation(STORE_ROUTES.produtoNovo);
  };

  const handleOpenTutorial = () => {
    void hapticMedium();
    onMenuOpenChange(false);
    setLocation(`${MARKETING_ROUTES.tutoriais}?novo=1`);
  };

  const handleOpenPatrocinador = () => {
    void hapticMedium();
    onMenuOpenChange(false);
    setLocation(`${MARKETING_ROUTES.patrocinadores}?novo=1`);
  };

  const handleOpenNovoEvento = () => {
    void hapticMedium();
    onMenuOpenChange(false);
    setLocation("/eventos?novo=1");
  };

  const isMobileNav = variant === "mobile-nav";
  const isFloatingOrange = variant === "floating-orange";
  const densityStyles = DENSITY_STYLES[density];

  const menuContent = (
    <DropdownMenuContent
      side="top"
      align={isMobileNav || isFloatingOrange ? "center" : "end"}
      sideOffset={isMobileNav || isFloatingOrange ? 12 : 4}
      collisionPadding={isMobileNav || isFloatingOrange ? 16 : 8}
      className="w-48 border-border bg-popover/95 backdrop-blur-xl"
    >
      <DropdownMenuLabel className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
        Criar
      </DropdownMenuLabel>
      <DropdownMenuSeparator className="bg-white/10" />
      <DropdownMenuItem
        onClick={handleOpenStudent}
        className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
      >
        <UserPlus className="w-4 h-4 text-orange-500" />
        Novo aluno
      </DropdownMenuItem>
      <DropdownMenuItem
        onClick={handleOpenInstructor}
        className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
      >
        <GraduationCap className="w-4 h-4 text-orange-500" />
        Novo instrutor
      </DropdownMenuItem>
      <DropdownMenuItem
        onClick={handleOpenTurma}
        className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
      >
        <Tag className="w-4 h-4 text-orange-500" />
        Nova turma
      </DropdownMenuItem>
      <DropdownMenuItem
        onClick={handleOpenModalidade}
        className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
      >
        <Layers className="w-4 h-4 text-orange-500" />
        Nova modalidade
      </DropdownMenuItem>
      <DropdownMenuItem
        onClick={handleOpenNovoEvento}
        className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
      >
        <CalendarDays className="w-4 h-4 text-orange-500" />
        Novo evento
      </DropdownMenuItem>
      <DropdownMenuItem
        onClick={handleOpenPlano}
        className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
      >
        <CreditCard className="w-4 h-4 text-orange-500" />
        Novo plano
      </DropdownMenuItem>
      <DropdownMenuItem
        onClick={handleOpenCupom}
        className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
      >
        <Ticket className="w-4 h-4 text-orange-500" />
        Novo cupom
      </DropdownMenuItem>
      {betaFlags?.storeEnabled && (
        <DropdownMenuItem
          onClick={handleOpenProduto}
          className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
        >
          <ShoppingBag className="w-4 h-4 text-orange-500" />
          Novo produto
        </DropdownMenuItem>
      )}
      {showMarketingQuickCreate && <DropdownMenuSeparator className="bg-white/10" />}
      {siteEnabled && (
        <DropdownMenuItem
          onClick={handleOpenTutorial}
          className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
        >
          <PlayCircle className="w-4 h-4 text-blue-400" />
          Novo tutorial
        </DropdownMenuItem>
      )}
      {sponsorsEnabled && (
        <DropdownMenuItem
          onClick={handleOpenPatrocinador}
          className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
        >
          <Award className="w-4 h-4 text-emerald-400" />
          Novo patrocinador
        </DropdownMenuItem>
      )}
    </DropdownMenuContent>
  );

  return (
    <DropdownMenu open={menuOpen} onOpenChange={onMenuOpenChange}>
      {isFloatingOrange ? (
        <DropdownMenuTrigger asChild>
          <button
            type="button"
            aria-label="Criar"
            className="flex items-center justify-center w-12 h-12 rounded-full bg-[#FF6D00] text-white shadow-[0_4px_12px_rgba(255,109,0,0.35)] hover:scale-105 active:scale-95 transition-all duration-300 shrink-0 self-center"
          >
            <Plus className="w-7 h-7" />
          </button>
        </DropdownMenuTrigger>
      ) : isMobileNav ? (
        <DropdownMenuTrigger asChild>
          <button
            type="button"
            aria-label="Criar"
            className="relative flex flex-col items-center justify-center flex-1 min-w-0 py-1 transition-all duration-300"
          >
            <div
              className={cn(
                "relative rounded-2xl transition-all duration-500",
                densityStyles.iconPadding,
                menuOpen ? "text-orange-500" : "text-slate-500",
              )}
            >
              {menuOpen && <div className="absolute inset-0 bg-orange-500/10 rounded-2xl" />}
              <Plus
                className={cn(
                  densityStyles.iconSize,
                  "transition-all duration-500",
                  menuOpen ? "scale-110 drop-shadow-[0_0_8px_rgba(249,115,22,0.4)]" : "scale-100",
                )}
              />
            </div>
          </button>
        </DropdownMenuTrigger>
      ) : (
        <DropdownMenuTrigger asChild>
          <button
            type="button"
            aria-label="Criar"
            className="fixed bottom-6 right-6 z-40 hidden md:grid place-items-center w-14 h-14 rounded-full bg-primary text-white shadow-lg btn-primary-glow hover:bg-primary/90 hover:scale-110 transition-transform"
          >
            <Plus className="w-7 h-7" />
          </button>
        </DropdownMenuTrigger>
      )}
      {menuContent}
    </DropdownMenu>
  );
}
