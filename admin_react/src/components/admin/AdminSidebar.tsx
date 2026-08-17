import * as React from "react";
import { useLocation } from "wouter";
import { motion } from "framer-motion";
import { moduleTabSpring } from "@/lib/motion";
import {
  Users,
  LogOut,
  Database,
  Calendar,
  CheckSquare,
  Globe,
  CreditCard,
  Target,
  MessageSquare,
  Plane,
  AlertCircle,
  Lightbulb,
  Bug,
  FileText,
  Gavel,
  LayoutDashboard,
  HardDrive,
  BarChart3,
  ListTodo,
  ShieldAlert,
  ChevronDown,
  FlaskConical,
  ExternalLink,
} from "lucide-react";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { cn } from "@/lib/utils";
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from "@/components/ui/collapsible";
import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarHeader,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  SidebarTrigger,
  SidebarGroup,
  SidebarGroupLabel,
  SidebarGroupContent,
  SidebarMenuSub,
  SidebarMenuSubButton,
  SidebarMenuSubItem,
} from "@/components/ui/sidebar";

const hideCrmUi = import.meta.env.VITE_HIDE_CRM_UI === "true";
const hubCrmUrl =
  import.meta.env.VITE_HUB_CRM_URL ?? "http://admin.localhost:3000/crm/leads?product=fitflow";

const crmNavItems = [
  { href: "/crm", icon: BarChart3, label: "Dashboard" },
  { href: "/crm/acoes", icon: ListTodo, label: "Tela de Ações" },
  { href: "/crm/leads", icon: Users, label: "Leads" },
  { href: "/crm/pilotos", icon: Plane, label: "Pilotos" },
  { href: "/crm/piloto-ativo", icon: LayoutDashboard, label: "Piloto Ativo" },
  { href: "/crm/teste", icon: FlaskConical, label: "Unidade de Teste" },
  { href: "/crm/mensagens", icon: FileText, label: "Mensagens CRM" },
];

const adminNavItems = [
  { href: "/tarefas", icon: CheckSquare, label: "Tarefas" },
  { href: "/dominios", icon: Globe, label: "Domínios" },
  { href: "/conta", icon: CreditCard, label: "Conta" },
  { href: "/mapa", icon: ShieldAlert, label: "Mapa Prospecção" },
  { href: "/calendario", icon: Calendar, label: "Calendário Editorial" },
  { href: "/backup", icon: HardDrive, label: "Backup" },
];

const validationNavItems = [
  { href: "/validacao", icon: LayoutDashboard, label: "Dashboard de Validação" },
  { href: "/crm/leads", icon: Users, label: "Unidades / Leads" },
  { href: "/validacao/conversas", icon: MessageSquare, label: "Conversas" },
  { href: "/validacao/travas", icon: AlertCircle, label: "Travas de Onboarding" },
  { href: "/validacao/bugs", icon: Bug, label: "Bugs do Piloto" },
  { href: "/validacao/pedidos", icon: Lightbulb, label: "Pedidos de Funcionalidade" },
  { href: "/validacao/aprendizados", icon: Target, label: "Aprendizados" },
  { href: "/validacao/scripts", icon: FileText, label: "Perguntas e Scripts" },
  { href: "/validacao/decisoes", icon: Gavel, label: "Decisões de Produto" },
];

function isCrmRoute(location: string) {
  return location === "/crm" || location.startsWith("/crm/");
}

export function AdminSidebar() {
  const [location, setLocation] = useLocation();
  const { logout } = useAdminAuth();
  const crmActive = isCrmRoute(location);
  const [crmOpen, setCrmOpen] = React.useState(crmActive);

  React.useEffect(() => {
    if (crmActive) setCrmOpen(true);
  }, [crmActive]);

  return (
    <Sidebar collapsible="icon" className="border-r border-sidebar-border bg-sidebar">
      <SidebarHeader className="flex items-center justify-between p-4">
        <div className="flex items-center gap-3 group-data-[collapsible=icon]:hidden">
          <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-orange-600">
            <Database className="h-5 w-5 text-white" />
          </div>
          <span className="text-lg font-bold text-sidebar-foreground">FitFlow</span>
        </div>
        <SidebarTrigger className="text-sidebar-foreground/60 hover:text-sidebar-foreground" />
      </SidebarHeader>

      <SidebarContent className="px-2 py-4">
        <SidebarGroup>
          <SidebarGroupLabel className="text-sidebar-foreground/50 uppercase text-xs font-semibold px-3 mb-2 divider-glow pb-2">
            Administração
          </SidebarGroupLabel>
          <SidebarGroupContent>
            <SidebarMenu>
              {!hideCrmUi && (
                <Collapsible open={crmOpen} onOpenChange={setCrmOpen} className="group/collapsible">
                  <SidebarMenuItem>
                    <CollapsibleTrigger asChild>
                      <SidebarMenuButton
                        tooltip="CRM"
                        className={cn(
                          "flex w-full items-center gap-3 rounded-lg px-3 py-2 transition-all duration-200",
                          crmActive
                            ? "border border-[#00F0FF] text-[#00F0FF] bg-[#00F0FF]/10 hover:bg-[#00F0FF] hover:text-black data-[active=true]:bg-[#00F0FF]/10 data-[active=true]:text-[#00F0FF]"
                            : "text-sidebar-foreground/70 hover:bg-[#00F0FF] hover:text-black border border-transparent data-[active=true]:bg-transparent",
                        )}
                      >
                        <Users className="h-5 w-5 shrink-0" />
                        <span className="flex-1 text-left group-data-[collapsible=icon]:hidden">
                          CRM
                        </span>
                        <ChevronDown
                          className={cn(
                            "h-4 w-4 shrink-0 transition-transform group-data-[collapsible=icon]:hidden",
                            crmOpen && "rotate-180",
                          )}
                        />
                      </SidebarMenuButton>
                    </CollapsibleTrigger>
                    <CollapsibleContent>
                      <SidebarMenuSub>
                        {crmNavItems.map((item) => (
                          <SidebarMenuSubItem key={item.href}>
                            <SidebarMenuSubButton
                              isActive={location === item.href}
                              onClick={() => setLocation(item.href)}
                              className={cn(
                                "cursor-pointer w-full",
                                location === item.href &&
                                  "border border-[#00F0FF] text-[#00F0FF] bg-[#00F0FF]/10 hover:bg-[#00F0FF] hover:text-black data-[active=true]:bg-[#00F0FF]/10 data-[active=true]:text-[#00F0FF]",
                                location !== item.href &&
                                  "hover:bg-[#00F0FF] hover:text-black border border-transparent data-[active=true]:bg-transparent",
                              )}
                            >
                              <item.icon className="h-4 w-4 shrink-0" />
                              <span>{item.label}</span>
                            </SidebarMenuSubButton>
                          </SidebarMenuSubItem>
                        ))}
                      </SidebarMenuSub>
                    </CollapsibleContent>
                  </SidebarMenuItem>
                </Collapsible>
              )}

              {hideCrmUi && (
                <SidebarMenuItem>
                  <SidebarMenuButton
                    asChild
                    tooltip="CRM no Hub"
                    className="text-sidebar-foreground/70 hover:bg-[#00F0FF] hover:text-black border border-transparent"
                  >
                    <a href={hubCrmUrl} target="_blank" rel="noopener noreferrer">
                      <ExternalLink className="h-5 w-5 shrink-0" />
                      <span className="group-data-[collapsible=icon]:hidden">CRM no Hub</span>
                    </a>
                  </SidebarMenuButton>
                </SidebarMenuItem>
              )}

              {adminNavItems.map((item) => {
                const isActive = location === item.href;
                return (
                  <SidebarMenuItem key={item.href} className="relative">
                    {isActive && (
                      <motion.div
                        layoutId="admin-sidebar-active"
                        className="absolute inset-0 rounded-lg bg-transparent"
                        transition={moduleTabSpring}
                      />
                    )}
                    <SidebarMenuButton
                      isActive={isActive}
                      onClick={() => setLocation(item.href)}
                      tooltip={item.label}
                      className={cn(
                        "relative flex items-center gap-3 rounded-lg px-3 py-2 transition-all duration-200",
                        isActive
                          ? "border border-[#00F0FF] text-[#00F0FF] bg-[#00F0FF]/10 hover:bg-[#00F0FF] hover:text-black data-[active=true]:bg-[#00F0FF]/10 data-[active=true]:text-[#00F0FF]"
                          : "text-sidebar-foreground/70 hover:bg-[#00F0FF] hover:text-black border border-transparent data-[active=true]:bg-transparent",
                      )}
                    >
                      <item.icon className="h-5 w-5 shrink-0" />
                      <span className="group-data-[collapsible=icon]:hidden">{item.label}</span>
                    </SidebarMenuButton>
                  </SidebarMenuItem>
                );
              })}
            </SidebarMenu>
          </SidebarGroupContent>
        </SidebarGroup>

        {!hideCrmUi && (
          <SidebarGroup className="mt-4">
            <SidebarGroupLabel className="text-sidebar-foreground/50 uppercase text-xs font-semibold px-3 mb-2 divider-glow pb-2">
              Validação FitFlow
            </SidebarGroupLabel>
            <SidebarGroupContent>
              <SidebarMenu>
                {validationNavItems.map((item) => {
                  const isActive = location === item.href;
                  return (
                    <SidebarMenuItem key={`${item.href}-${item.label}`} className="relative">
                      {isActive && (
                        <motion.div
                          layoutId="admin-sidebar-active"
                          className="absolute inset-0 rounded-lg bg-transparent"
                          transition={moduleTabSpring}
                        />
                      )}
                      <SidebarMenuButton
                        isActive={isActive}
                        onClick={() => setLocation(item.href)}
                        tooltip={item.label}
                        className={cn(
                          "relative flex items-center gap-3 rounded-lg px-3 py-2 transition-all duration-200",
                          isActive
                            ? "border border-[#00F0FF] text-[#00F0FF] bg-[#00F0FF]/10 hover:bg-[#00F0FF] hover:text-black data-[active=true]:bg-[#00F0FF]/10 data-[active=true]:text-[#00F0FF]"
                            : "text-sidebar-foreground/70 hover:bg-[#00F0FF] hover:text-black border border-transparent data-[active=true]:bg-transparent",
                        )}
                      >
                        <item.icon className="h-5 w-5 shrink-0" />
                        <span className="group-data-[collapsible=icon]:hidden">{item.label}</span>
                      </SidebarMenuButton>
                    </SidebarMenuItem>
                  );
                })}
              </SidebarMenu>
            </SidebarGroupContent>
          </SidebarGroup>
        )}
      </SidebarContent>

      <SidebarFooter className="p-4 border-t border-sidebar-border">
        <SidebarMenu>
          <SidebarMenuItem>
            <SidebarMenuButton
              onClick={logout}
              tooltip="Sair"
              className="flex items-center gap-3 rounded-lg px-3 py-2 text-sidebar-foreground/70 hover:bg-red-500/10 hover:text-red-400 transition-all duration-200"
            >
              <LogOut className="h-5 w-5 shrink-0" />
              <span className="group-data-[collapsible=icon]:hidden">Sair</span>
            </SidebarMenuButton>
          </SidebarMenuItem>
        </SidebarMenu>
      </SidebarFooter>
    </Sidebar>
  );
}
