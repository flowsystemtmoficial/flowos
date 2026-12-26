"use client";

import { Bell, CheckCircle2 } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { useImob, useLeads, useMyScreens, useStages, useTasks, useTenant, useTickets } from "@/lib/imob-app/queries";
import { dateTime, isClick, leadLabel } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";

/** Avisos montados com o que o app já carrega; somem quando a pendência é resolvida. */
function useNotices() {
  const manager = !!useTenant().data?.isManager;
  const screens = useMyScreens();
  const leads = useLeads();
  const { entry } = useStages();
  const tasks = useTasks();
  const tickets = useTickets();
  const plan = useImob<{ paymentStatus: string }>("getMyPlan", {}, { enabled: manager });
  const [now] = useState(() => new Date());
  const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1).getTime();
  // Aviso de tela desligada não teria para onde levar.
  const agenda = screens.allowed("agenda");
  const canLeads = screens.allowed("atendimentos");

  return [
    ...(screens.allowed("plano") && plan.data?.paymentStatus === "atrasado"
      ? [{ key: "plan", title: "Mensalidade atrasada", detail: "Veja o plano e pague.", href: "/painel/plano", color: "#EF4444" }]
      : []),
    ...(tasks.data ?? []).filter((t) => t.dueAt < tomorrow && (agenda || (canLeads && t.leadId))).map((t) => ({
      key: t._id,
      title: `${t.dueAt < now.getTime() ? "Atrasado" : "Hoje"}: ${t.title}`,
      detail: [t.leadName, dateTime(t.dueAt)].filter(Boolean).join(" · "),
      href: t.leadId && canLeads ? `/painel/atendimentos?lead=${t.leadId}` : "/painel/agenda",
      color: "#F59E0B",
    })),
    ...(canLeads ? leads.data ?? [] : []).filter((l) => !isClick(l) && l.status === entry).map((l) => ({
      key: l._id,
      title: `${leadLabel(l)} aguarda resposta`,
      detail: [l.propertyTitle, dateTime(l.createdAt)].filter(Boolean).join(" · "),
      href: `/painel/atendimentos?lead=${l._id}`,
      color: "#38BDF8",
    })),
    ...(screens.allowed("suporte") ? tickets.data ?? [] : []).filter((t) => t.status === "answered").map((t) => ({
      key: t._id, title: `Suporte respondeu: ${t.subject}`, detail: t.adminReply ?? "", href: "/painel/suporte", color: "#10B981",
    })),
  ];
}

/** Sino do header: as notificações abrem aqui mesmo, sem tela própria. */
export function NotificationsPopover({ className }: { className: string }) {
  const notices = useNotices();
  const [open, setOpen] = useState(false);
  const count = notices.length;
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger title="Notificações" aria-label={count > 0 ? `Notificações (${count})` : "Notificações"}
        className={cn(className, "cursor-pointer", open && "bg-primary/15 text-primary")}>
        <Bell className="size-4" />
        {count > 0 && (
          <span className="absolute -right-1 -top-1 rounded-full bg-red-500 px-1 text-[10px] font-bold leading-4 text-white">{count > 99 ? "99+" : count}</span>
        )}
      </PopoverTrigger>
      <PopoverContent align="end" sideOffset={10} className="w-[min(22rem,calc(100vw-2rem))] overflow-hidden rounded-2xl border-border bg-card p-0 text-card-foreground">
        <div className="flex items-center justify-between border-b border-border px-4 py-3">
          <p className="font-bold">Notificações</p>
          {count > 0 && <span className="text-xs text-muted-foreground">{count} {count === 1 ? "pendência" : "pendências"}</span>}
        </div>
        {count === 0 ? (
          <div className="flex flex-col items-center gap-2 px-4 py-8 text-sm text-muted-foreground">
            <CheckCircle2 className="size-8 text-emerald-500" /> Tudo em dia.
          </div>
        ) : (
          <div className="max-h-[60vh] overflow-y-auto p-1">
            {notices.map((n) => (
              <Link key={n.key} href={n.href} onClick={() => setOpen(false)} className="flex items-start gap-3 rounded-xl px-3 py-2 hover:bg-muted">
                <span className="mt-1.5 size-2 shrink-0 rounded-full" style={{ background: n.color }} />
                <span className="min-w-0">
                  <span className="block text-sm font-semibold">{n.title}</span>
                  <span className="block truncate text-xs text-muted-foreground">{n.detail}</span>
                </span>
              </Link>
            ))}
          </div>
        )}
      </PopoverContent>
    </Popover>
  );
}
