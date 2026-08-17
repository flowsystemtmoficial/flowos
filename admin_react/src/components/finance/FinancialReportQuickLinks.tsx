import { Link } from "wouter";
import {
  Bell,
  CalendarDays,
  CreditCard,
  Landmark,
  QrCode,
  ShoppingBag,
  Ticket,
  Wallet,
} from "lucide-react";
import { FINANCE_ROUTES } from "@/lib/financeRoutes";
import { STORE_ROUTES } from "@/lib/storeRoutes";
import { Button } from "@/components/ui/button";

type Props = {
  storeEnabled: boolean;
  eventsEnabled: boolean;
};

export function FinancialReportQuickLinks({ storeEnabled, eventsEnabled }: Props) {
  const links = [
    { href: FINANCE_ROUTES.inadimplentes, label: "Inadimplentes", icon: Bell },
    { href: FINANCE_ROUTES.banco, label: "Banco", icon: Landmark },
    { href: FINANCE_ROUTES.cupons, label: "Cupons", icon: Ticket },
    ...(storeEnabled ? [{ href: STORE_ROUTES.hub, label: "Loja", icon: ShoppingBag }] : []),
    ...(eventsEnabled ? [{ href: "/eventos", label: "Eventos", icon: CalendarDays }] : []),
    { href: "/marketing/pagamentos", label: "Patrocinadores", icon: Wallet },
    { href: FINANCE_ROUTES.planos, label: "Planos", icon: CreditCard },
  ];

  return (
    <div className="rounded-2xl border border-card-border p-4 sm:p-5 bg-card shadow-card card-accent-top">
      <h3 className="text-xs font-black text-card-foreground uppercase tracking-wider mb-3">
        Atalhos operacionais
      </h3>
      <div className="flex flex-wrap gap-2">
        {links.map((item) => {
          const Icon = item.icon;
          return (
            <Link key={item.href} href={item.href}>
              <Button variant="outline" size="sm" className="h-9 text-xs font-bold">
                <Icon className="w-3.5 h-3.5 mr-1.5" />
                {item.label}
              </Button>
            </Link>
          );
        })}
      </div>
    </div>
  );
}
