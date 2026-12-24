"use client";

import Link from "next/link";
import { useState } from "react";
import { useImob, useLeads, useTasks, useTenant, useTickets, useStages } from "@/lib/imob-app/queries";
import { dateTime, isClick, leadLabel } from "@/lib/imob-app/types";
import { Card, Empty, Page } from "./ui";

/** Avisos montados com o que o app já carrega; somem quando a pendência é resolvida. */
export default function NotificationsScreen() {
  const manager = !!useTenant().data?.isManager;
  const leads = useLeads();
  const { entry } = useStages();
  const tasks = useTasks();
  const tickets = useTickets();
  const plan = useImob<{ paymentStatus: string }>("getMyPlan", {}, { enabled: manager });
  const [now] = useState(() => new Date());
  const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1).getTime();

  const notices = [
    ...(plan.data?.paymentStatus === "atrasado"
      ? [{ key: "plan", title: "Mensalidade atrasada", detail: "Veja o plano e pague.", href: "/painel/plano", color: "#EF4444" }]
      : []),
    ...(tasks.data ?? []).filter((t) => t.dueAt < tomorrow).map((t) => ({
      key: t._id,
      title: `${t.dueAt < now.getTime() ? "Atrasado" : "Hoje"}: ${t.title}`,
      detail: [t.leadName, dateTime(t.dueAt)].filter(Boolean).join(" · "),
      href: t.leadId ? `/painel/atendimentos?lead=${t.leadId}` : "/painel/agenda",
      color: "#F59E0B",
    })),
    ...(leads.data ?? []).filter((l) => !isClick(l) && l.status === entry).map((l) => ({
      key: l._id,
      title: `${leadLabel(l)} aguarda resposta`,
      detail: [l.propertyTitle, dateTime(l.createdAt)].filter(Boolean).join(" · "),
      href: `/painel/atendimentos?lead=${l._id}`,
      color: "#38BDF8",
    })),
    ...(tickets.data ?? []).filter((t) => t.status === "answered").map((t) => ({
      key: t._id, title: `Suporte respondeu: ${t.subject}`, detail: t.adminReply ?? "", href: "/painel/suporte", color: "#10B981",
    })),
  ];
  return (
    <Page title="Notificações">
      {notices.length === 0 && <Empty>Nada pendente.</Empty>}
      <div className="max-w-2xl space-y-2">
        {notices.map((n) => (
          <Link key={n.key} href={n.href} className="block">
            <Card className="flex items-start gap-3 p-3 hover:border-primary">
              <span className="mt-1.5 size-2 shrink-0 rounded-full" style={{ background: n.color }} />
              <span className="min-w-0">
                <span className="block text-sm font-semibold">{n.title}</span>
                <span className="block truncate text-xs text-muted-foreground">{n.detail}</span>
              </span>
            </Card>
          </Link>
        ))}
      </div>
    </Page>
  );
}
