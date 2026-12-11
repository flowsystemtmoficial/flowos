import type { ReactNode } from "react";
import { useEffect } from "react";
import { motion } from "framer-motion";
import { useLocation } from "wouter";
import { Settings, User, ShieldCheck, Plug, Users } from "lucide-react";
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { useAuth } from "@/hooks/use-auth";
import {
  type SettingsSection,
  settingsRoutes,
  ADMIN_SETTINGS_SECTIONS,
} from "@/lib/settingsRoutes";
import { cn } from "@/lib/utils";

const TAB_ITEMS: {
  id: SettingsSection;
  label: string;
  href: string;
  icon: typeof User;
  adminOnly?: boolean;
}[] = [
  { id: "perfil", label: "Perfil", href: settingsRoutes.perfil, icon: User },
  { id: "admin", label: "Admin", href: settingsRoutes.admin, icon: Users, adminOnly: true },
  {
    id: "seguranca",
    label: "Segurança",
    href: settingsRoutes.seguranca,
    icon: ShieldCheck,
  },
  {
    id: "integracoes",
    label: "Integrações",
    href: settingsRoutes.integracoes,
    icon: Plug,
    adminOnly: true,
  },
];

const SECTION_DESCRIPTIONS: Record<SettingsSection, string> = {
  perfil: "Gerencie seus dados pessoais e as informações do seu negócio.",
  admin: "Gerencie quem tem acesso ao painel administrativo.",
  seguranca: "Altere sua senha de acesso.",
  integracoes:
    "Conecte serviços externos para automatizar pagamentos e outras rotinas.",
};

interface SettingsLayoutProps {
  activeSection: SettingsSection;
  children: ReactNode;
}

export function SettingsLayout({ activeSection, children }: SettingsLayoutProps) {
  const { user } = useAuth();
  const [, setLocation] = useLocation();
  const isAdmin = user?.role === "admin";

  const visibleTabs = TAB_ITEMS.filter((tab) => !tab.adminOnly || isAdmin);

  useEffect(() => {
    if (
      user &&
      !isAdmin &&
      ADMIN_SETTINGS_SECTIONS.includes(activeSection)
    ) {
      setLocation(settingsRoutes.perfil);
    }
  }, [user, isAdmin, activeSection, setLocation]);

  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.35, ease: "easeOut" }}
      className="min-h-full flex flex-col ambient-glow pb-32 md:pb-10"
    >
      <div className="pb-5 w-full space-y-4">
        <div className="space-y-3">
          <h1 className="text-2xl font-bold text-foreground flex items-center gap-3">
            <div className="p-2 icon-gradient-orange rounded-xl border border-primary/20 shrink-0">
              <Settings className="w-5 h-5 text-primary" />
            </div>
            Configurações
          </h1>
          <p className="text-sm text-muted-foreground max-w-xl">
            {SECTION_DESCRIPTIONS[activeSection]}
          </p>
        </div>

        <Tabs value={activeSection} className="w-full">
          <div className="overflow-x-auto -mx-1 px-1">
            <TabsList className="h-auto w-max min-w-full sm:min-w-0 bg-muted/50 border border-card-border p-1">
              {visibleTabs.map((tab) => (
                <TabsTrigger
                  key={tab.id}
                  value={tab.id}
                  className={cn(
                    "gap-1.5 data-[state=active]:bg-background",
                    "shrink-0",
                  )}
                  onClick={() => setLocation(tab.href)}
                >
                  <tab.icon className="w-3.5 h-3.5" />
                  {tab.label}
                </TabsTrigger>
              ))}
            </TabsList>
          </div>
        </Tabs>
      </div>

      <div className="pb-8 w-full flex-1">{children}</div>
    </motion.div>
  );
}
