// Pendências do painel, usadas pelo sino e pelos contadores do menu; somem quando são resolvidas.
import { useQuery } from "@tanstack/react-query";
import { query } from "@/lib/imob-app/api";
import { useAln } from "@/lib/gestao/queries";
import { dueOf, isImobTask, isOpen, ownProject, today } from "@/lib/gestao/tasks";
import { isActive, paymentOf, useTenants, whatsappUrl } from "@/lib/gestao/tenants";
import { SOURCES, useOpenErrors, when } from "./product";
import { P } from "@/lib/gestao/product";

type Ticket = { _id?: string; id?: string; subject?: string; status?: string; tenantName?: string | null };
type Task = {
  _id: string; titulo?: string; atrasada?: boolean; status?: string; statusEfetivo?: string; prazo?: string | null; dataInicio?: string | null;
  projectId?: string | null; projetoTitulo?: string | null; notaRapida?: string | null;
};
type Tasks = { tarefas?: Task[]; opcoes?: { projetos?: { _id: string; titulo?: string }[] } };
/** O que dá para fazer sem sair do sino: chamar no WhatsApp, resolver o erro ou concluir a tarefa. */
export type Notice = { key: string; title: string; detail: string; href: string; whatsapp?: string | null; errorId?: string; taskId?: string };

export type Tone = "red" | "amber";
export type Badge = { count: number; tone: Tone };

/** Seções que viram sinal vital e jogada, da mais urgente para a menos. */
export const PRIORITY: { href: string; verb: string; signal?: [one: string, many: string] }[] = [
  { href: "/gestao/clientes", verb: "Cobrar", signal: ["atraso", "atrasos"] },
  { href: "/gestao/suporte/erros", verb: "Corrigir", signal: ["erro", "erros"] },
  { href: "/gestao/suporte", verb: "Responder", signal: ["chamado", "chamados"] },
  { href: "/gestao/tarefas", verb: "Concluir" },
];

export function usePendencias() {
  const tickets = useQuery({ queryKey: ["adminListTickets", { status: "all" }], queryFn: () => query<Ticket[]>(`${P.ns}:adminListTickets`, { status: "all" }), refetchInterval: 60_000 });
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
        key: t.id, title: t.name, detail: "Mensalidade atrasada", href: `/gestao/clientes/${t.id}`, whatsapp: whatsappUrl(t.whatsapp),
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
        taskId: t._id,
      })),
    },
    {
      label: "Erros abertos",
      href: "/gestao/suporte/erros",
      tone: "red",
      failed: errors.isError,
      items: (errors.data ?? []).map((e) => ({
        key: e._id,
        title: e.message || "Erro",
        detail: `${SOURCES[e.sourceApp ?? ""] ?? e.sourceApp} · ${when(e.lastSeenAt)}`,
        href: "/gestao/suporte/erros",
        errorId: e._id,
      })),
    },
  ];

  /** Contador de cada tela do menu, pela rota. */
  const badges: Record<string, Badge> = Object.fromEntries(
    sections.filter((s) => s.items.length > 0).map((s) => [s.href, { count: s.items.length, tone: s.tone }]),
  );
  // Os erros são uma aba do Suporte: o menu soma os dois no mesmo item.
  const bugs = badges["/gestao/suporte/erros"];
  if (bugs) badges["/gestao/suporte"] = { count: bugs.count + (badges["/gestao/suporte"]?.count ?? 0), tone: "red" };
  const loading = [tickets, tenants, tasks, errors].some((q) => q.isLoading);

  /** Pendências em ordem de urgência; `section` é a rota da seção de origem. */
  const plays = PRIORITY.flatMap(({ href, verb }) =>
    (sections.find((s) => s.href === href)?.items ?? []).map((item) => ({ ...item, verb, section: href })),
  );

  return { sections, badges, plays, loading };
}
