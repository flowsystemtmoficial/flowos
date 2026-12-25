// Pendências do painel, usadas pelo sino e pelos contadores do menu; somem quando são resolvidas.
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

export type Tone = "red" | "amber";
export type Badge = { count: number; tone: Tone };

export function usePendencias() {
  const tickets = useImob<Ticket[]>("adminListTickets", { status: "all" }, { refetchInterval: 60_000 });
  const tenants = useTenants();
  const tasks = useAln<Tasks>("listTarefas");
  const errors = useOpenErrors(Object.keys(SOURCES));

  const own = ownProject(tasks.data?.opcoes?.projetos ?? []);
  const due = (tasks.data?.tarefas ?? [])
    .filter((t) => isImobTask(t, own) && isOpen(t) && (t.atrasada || (!!dueOf(t) && dueOf(t) <= today())))
    .sort((a, b) => dueOf(a).localeCompare(dueOf(b)));

  const sections: { label: string; href: string; tone: Tone; failed: boolean; items: Notice[] }[] = [
    {
      label: "Suporte",
      href: "/gestao/suporte",
      tone: "amber",
      failed: tickets.isError,
      items: (tickets.data ?? []).filter((t) => (t.status || "open") === "open").map((t) => ({
        key: String(t._id ?? t.id), title: t.subject || "Chamado", detail: t.tenantName || "Cliente", href: "/gestao/suporte",
      })),
    },
    {
      label: "Pagamentos atrasados",
      href: "/gestao/clientes",
      tone: "red",
      failed: tenants.isError,
      items: (tenants.data ?? []).filter((t) => isActive(t) && paymentOf(t) === "atrasado").map((t) => ({
        key: t.id, title: t.name, detail: "Mensalidade atrasada", href: `/gestao/clientes/${t.id}`,
      })),
    },
    {
      label: "Tarefas vencidas ou de hoje",
      href: "/gestao/tarefas",
      tone: "amber",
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
      tone: "red",
      failed: errors.isError,
      items: (errors.data ?? []).map((e) => ({
        key: e._id,
        title: e.message || "Erro",
        detail: `${SOURCES[e.sourceApp ?? ""] ?? e.sourceApp} · ${when(e.lastSeenAt)}`,
        href: "/gestao/logs-erros",
      })),
    },
  ];

  /** Contador de cada tela do menu, pela rota. */
  const badges: Record<string, Badge> = Object.fromEntries(
    sections.filter((s) => s.items.length > 0).map((s) => [s.href, { count: s.items.length, tone: s.tone }]),
  );
  const loading = [tickets, tenants, tasks, errors].some((q) => q.isLoading);

  return { sections, badges, loading };
}
