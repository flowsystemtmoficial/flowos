"use client";

// Pendências do painel; somem quando são resolvidas.
import { Bell } from "lucide-react";
import Link from "next/link";
import { Fragment } from "react";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { useImob } from "@/lib/imob-app/queries";
import { useAln } from "@/lib/imob-gestao/queries";
import { dueOf, isImobTask, isOpen, ownProject, today } from "@/lib/imob-gestao/tasks";
import { isActive, paymentOf, useTenants } from "@/lib/imob-gestao/tenants";
import { SOURCES, useOpenErrors, when } from "./product";

type Ticket = { _id?: string; id?: string; subject?: string; status?: string; tenantName?: string | null };
type Task = {
  _id: string; titulo?: string; atrasada?: boolean; status?: string; statusEfetivo?: string; prazo?: string | null; dataInicio?: string | null;
  projectId?: string | null; projetoTitulo?: string | null; notaRapida?: string | null;
};
type Tasks = { tarefas?: Task[]; opcoes?: { projetos?: { _id: string; titulo?: string }[] } };
type Notice = { key: string; title: string; detail: string; href: string };

const LIMIT = 5;

export function NotificationsBell() {
  const tickets = useImob<Ticket[]>("adminListTickets", { status: "all" }, { refetchInterval: 60_000 });
  const tenants = useTenants();
  const tasks = useAln<Tasks>("listTarefas");
  const errors = useOpenErrors(Object.keys(SOURCES));

  const own = ownProject(tasks.data?.opcoes?.projetos ?? []);
  const due = (tasks.data?.tarefas ?? [])
    .filter((t) => isImobTask(t, own) && isOpen(t) && (t.atrasada || (!!dueOf(t) && dueOf(t) <= today())))
    .sort((a, b) => dueOf(a).localeCompare(dueOf(b)));

  const sections: { label: string; href: string; failed: boolean; items: Notice[] }[] = [
    {
      label: "Suporte",
      href: "/gestao/suporte",
      failed: tickets.isError,
      items: (tickets.data ?? []).filter((t) => (t.status || "open") === "open").map((t) => ({
        key: String(t._id ?? t.id), title: t.subject || "Chamado", detail: t.tenantName || "Cliente", href: "/gestao/suporte",
      })),
    },
    {
      label: "Pagamentos atrasados",
      href: "/gestao/clientes",
      failed: tenants.isError,
      items: (tenants.data ?? []).filter((t) => isActive(t) && paymentOf(t) === "atrasado").map((t) => ({
        key: t.id, title: t.name, detail: "Mensalidade atrasada", href: `/gestao/clientes/${t.id}`,
      })),
    },
    {
      label: "Tarefas vencidas ou de hoje",
      href: "/gestao/tarefas",
      failed: tasks.isError,
      items: due.map((t) => ({
        key: t._id,
        title: t.titulo || "Tarefa",
        detail: t.atrasada || dueOf(t) < today() ? "Atrasada" : "Para hoje",
        href: "/gestao/tarefas",
      })),
    },
    {
      label: "Erros abertos",
      href: "/gestao/logs-erros",
      failed: errors.isError,
      items: (errors.data ?? []).map((e) => ({
        key: e._id,
        title: e.message || "Erro",
        detail: `${SOURCES[e.sourceApp ?? ""] ?? e.sourceApp} · ${when(e.lastSeenAt)}`,
        href: "/gestao/logs-erros",
      })),
    },
  ];
  const total = sections.reduce((sum, s) => sum + s.items.length, 0);
  const failed = sections.filter((s) => s.failed);
  const loading = [tickets, tenants, tasks, errors].some((q) => q.isLoading);
  const visible = sections.filter((s) => s.items.length > 0);

  return (
    <DropdownMenu>
      <DropdownMenuTrigger
        aria-label={total ? `Notificações: ${total} pendentes` : "Notificações"}
        className="relative ml-auto flex size-9 cursor-pointer items-center justify-center rounded-full border border-border bg-card hover:bg-muted"
      >
        <Bell className="size-4" />
        {total > 0 && (
          <span className="absolute -right-1 -top-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-red-500 px-1 text-[10px] font-bold text-white">
            {total > 99 ? "99+" : total}
          </span>
        )}
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="max-h-[70vh] w-80 max-w-[calc(100vw-2rem)] overflow-y-auto">
        {visible.map((s, i) => (
          <Fragment key={s.label}>
            {i > 0 && <DropdownMenuSeparator />}
            <DropdownMenuLabel>{s.label} ({s.items.length})</DropdownMenuLabel>
            {s.items.slice(0, LIMIT).map((n) => (
              <DropdownMenuItem key={n.key} asChild className="cursor-pointer flex-col items-start gap-0.5">
                <Link href={n.href}>
                  <span className="line-clamp-2 w-full break-words">{n.title}</span>
                  <span className="w-full truncate text-xs text-muted-foreground">{n.detail}</span>
                </Link>
              </DropdownMenuItem>
            ))}
            {s.items.length > LIMIT && (
              <DropdownMenuItem asChild className="cursor-pointer text-xs text-primary">
                <Link href={s.href}>Ver todos</Link>
              </DropdownMenuItem>
            )}
          </Fragment>
        ))}
        {failed.length > 0 && (
          <DropdownMenuLabel className="font-normal text-red-500">Não carregou: {failed.map((s) => s.label).join(", ")}.</DropdownMenuLabel>
        )}
        {total === 0 && failed.length === 0 && (
          <DropdownMenuLabel className="font-normal text-muted-foreground">{loading ? "Carregando…" : "Nada pendente."}</DropdownMenuLabel>
        )}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
