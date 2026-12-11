import * as React from "react";
import { useLocation } from "wouter";
import { PlatformLogo } from "@/components/brand/PlatformLogo";
import {
  Users,
  LogOut,
  Calendar,
  CheckSquare,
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
} from "lucide-react";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { cn } from "@/lib/utils";
import { adminPath } from "@/lib/urls";
import {
  Collapsible,
  CollapsibleContent,
  CollapsibleTrigger,
} from "@/components/ui/collapsible";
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

const crmNavItems = [
  { href: adminPath("/crm"), icon: BarChart3, label: "Dashboard" },
  { href: adminPath("/crm/acoes"), icon: ListTodo, label: "Tela de Ações" },
  { href: adminPath("/crm/leads"), icon: Users, label: "Leads" },
  { href: adminPath("/crm/pilotos"), icon: Plane, label: "Pilotos" },
  { href: adminPath("/crm/piloto-ativo"), icon: LayoutDashboard, label: "Piloto Ativo" },
  { href: adminPath("/crm/teste"), icon: FlaskConical, label: "CT de Teste" },
  { href: adminPath("/crm/mensagens"), icon: FileText, label: "Mensagens CRM" },
];

const adminNavItems = [
  { href: adminPath("/tarefas"), icon: CheckSquare, label: "Tarefas" },
  { href: adminPath("/conta"), icon: CreditCard, label: "Conta" },
  { href: adminPath("/mapa"), icon: ShieldAlert, label: "Mapa Prospecção" },
  { href: adminPath("/calendario"), icon: Calendar, label: "Calendário Editorial" },
  { href: adminPath("/backup"), icon: HardDrive, label: "Backup" },
];

const validationNavItems = [
  { href: adminPath("/validacao"), icon: LayoutDashboard, label: "Dashboard de Validação" },
  { href: adminPath("/crm/leads"), icon: Users, label: "CTs / Leads" },
  { href: adminPath("/validacao/conversas"), icon: MessageSquare, label: "Conversas" },
  { href: adminPath("/validacao/travas"), icon: AlertCircle, label: "Travas de Onboarding" },
  { href: adminPath("/validacao/bugs"), icon: Bug, label: "Bugs do Piloto" },
  { href: adminPath("/validacao/pedidos"), icon: Lightbulb, label: "Pedidos de Funcionalidade" },
  { href: adminPath("/validacao/aprendizados"), icon: Target, label: "Aprendizados" },
  { href: adminPath("/validacao/scripts"), icon: FileText, label: "Perguntas e Scripts" },
  { href: adminPath("/validacao/decisoes"), icon: Gavel, label: "Decisões de Produto" },
];

function isCrmRoute(location: string) {
  const crmBase = adminPath("/crm");
  return location === crmBase || location.startsWith(`${crmBase}/`);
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
        <div className="group-data-[collapsible=icon]:hidden">
          <PlatformLogo variant="full" height={32} />
        </div>
        <SidebarTrigger className="text-sidebar-foreground" />
      </SidebarHeader>

      <SidebarContent>
        <SidebarGroup>
          <SidebarGroupLabel>CRM</SidebarGroupLabel>
          <SidebarGroupContent>
            <SidebarMenu>
              <Collapsible open={crmOpen} onOpenChange={setCrmOpen}>
                <SidebarMenuItem>
                  <CollapsibleTrigger asChild>
                    <SidebarMenuButton
                      className={cn(crmActive && "bg-sidebar-accent text-sidebar-accent-foreground")}
                    >
                      <BarChart3 className="h-4 w-4" />
                      <span>CRM</span>
                      <ChevronDown
                        className={cn(
                          "ml-auto h-4 w-4 transition-transform",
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
                            asChild
                            isActive={location === item.href}
                          >
                            <button type="button" onClick={() => setLocation(item.href)}>
                              <item.icon className="h-4 w-4" />
                              <span>{item.label}</span>
                            </button>
                          </SidebarMenuSubButton>
                        </SidebarMenuSubItem>
                      ))}
                    </SidebarMenuSub>
                  </CollapsibleContent>
                </SidebarMenuItem>
              </Collapsible>
            </SidebarMenu>
          </SidebarGroupContent>
        </SidebarGroup>

        <SidebarGroup>
          <SidebarGroupLabel>Administração</SidebarGroupLabel>
          <SidebarGroupContent>
            <SidebarMenu>
              {adminNavItems.map((item) => (
                <SidebarMenuItem key={item.href}>
                  <SidebarMenuButton
                    asChild
                    isActive={location === item.href}
                    tooltip={item.label}
                  >
                    <button type="button" onClick={() => setLocation(item.href)}>
                      <item.icon className="h-4 w-4" />
                      <span>{item.label}</span>
                    </button>
                  </SidebarMenuButton>
                </SidebarMenuItem>
              ))}
            </SidebarMenu>
          </SidebarGroupContent>
        </SidebarGroup>

        <SidebarGroup>
          <SidebarGroupLabel>Validação</SidebarGroupLabel>
          <SidebarGroupContent>
            <SidebarMenu>
              {validationNavItems.map((item) => (
                <SidebarMenuItem key={item.href}>
                  <SidebarMenuButton
                    asChild
                    isActive={location === item.href}
                    tooltip={item.label}
                  >
                    <button type="button" onClick={() => setLocation(item.href)}>
                      <item.icon className="h-4 w-4" />
                      <span>{item.label}</span>
                    </button>
                  </SidebarMenuButton>
                </SidebarMenuItem>
              ))}
            </SidebarMenu>
          </SidebarGroupContent>
        </SidebarGroup>
      </SidebarContent>

      <SidebarFooter className="p-4">
        <SidebarMenu>
          <SidebarMenuItem>
            <SidebarMenuButton
              onClick={() => {
                logout();
                setLocation(adminPath("/login"));
              }}
              className="text-red-400 hover:text-red-300 hover:bg-red-500/10"
            >
              <LogOut className="h-4 w-4" />
              <span>Sair</span>
            </SidebarMenuButton>
          </SidebarMenuItem>
        </SidebarMenu>
      </SidebarFooter>
    </Sidebar>
  );
}
