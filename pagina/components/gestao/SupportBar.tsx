"use client";

// Barra de comando do Suporte: quem está esperando, há quanto tempo e por onde começar.
import { CheckCircle2, Play, Search } from "lucide-react";
import { cn } from "@/lib/utils";
import { Btn, inputClass } from "@/components/imobgrowth/app/ui";
import { Chips } from "./parts";

export type Ticket = {
  _id?: string; id?: string; subject?: string; message?: string; status?: string; adminReply?: string | null;
  createdAt?: string; repliedAt?: string | null; tenantId?: string; tenantName?: string | null; tenantWhatsapp?: string | null;
};
export type Filter = "open" | "late" | "answered" | "closed" | "all";

const HOUR = 3_600_000;
/** Horas de espera a partir das quais o chamado vira atenção e, depois, atraso. */
const WARN_HOURS = 4;
const LATE_HOURS = 24;

export const HEAT = {
  ok: { bar: "bg-emerald-500", text: "text-emerald-500" },
  warn: { bar: "bg-amber-400", text: "text-amber-500" },
  late: { bar: "bg-red-500", text: "text-red-500" },
};
export type Heat = keyof typeof HEAT;

export const idOf = (t: Ticket) => String(t._id ?? t.id);
export const statusOf = (t: Ticket) => t.status || "open";
export const openedAt = (t: Ticket) => (t.createdAt ? new Date(t.createdAt).getTime() : 0);
export const waitOf = (t: Ticket, now: number) => (t.createdAt ? Math.max(0, now - openedAt(t)) : 0);
export const heatOf = (wait: number): Heat => (wait >= LATE_HOURS * HOUR ? "late" : wait >= WARN_HOURS * HOUR ? "warn" : "ok");
export const isLate = (t: Ticket, now: number) => statusOf(t) === "open" && heatOf(waitOf(t, now)) === "late";

export function age(ms: number) {
  if (ms < HOUR) return `${Math.max(1, Math.round(ms / 60_000))}min`;
  if (ms < 48 * HOUR) return `${Math.floor(ms / HOUR)}h`;
  return `${Math.floor(ms / (24 * HOUR))}d`;
}

/** Mediana, para um chamado esquecido não distorcer o número. */
function medianReply(tickets: Ticket[]) {
  const times = tickets
    .filter((t) => t.repliedAt && t.createdAt)
    .map((t) => Math.max(0, new Date(t.repliedAt!).getTime() - openedAt(t)))
    .sort((a, b) => a - b);
  if (!times.length) return null;
  const half = Math.floor(times.length / 2);
  return times.length % 2 ? times[half] : (times[half - 1] + times[half]) / 2;
}

type MetricProps = { label: string; value: string | number; tone?: Heat; active?: boolean; onClick?: () => void };

function Metric({ label, value, tone, active, onClick }: MetricProps) {
  return (
    <button
      type="button"
      onClick={onClick}
      disabled={!onClick}
      aria-pressed={active}
      className={cn(
        "rounded-xl border bg-card px-3 py-2 text-left enabled:cursor-pointer enabled:hover:bg-muted",
        active ? "border-primary" : "border-border",
      )}
    >
      <span className={cn("block text-xl font-bold tabular-nums", tone && HEAT[tone].text)}>{value}</span>
      <span className="block truncate text-[11px] text-muted-foreground">{label}</span>
    </button>
  );
}

type Props = {
  /** `undefined` enquanto não há resposta do servidor. */
  tickets?: Ticket[];
  failed: boolean;
  now: number;
  filter: Filter;
  onFilter: (f: Filter) => void;
  search: string;
  onSearch: (s: string) => void;
  onOpen: (t: Ticket) => void;
  hidden?: boolean;
};

export function SupportBar({ tickets, failed, now, filter, onFilter, search, onSearch, onOpen, hidden }: Props) {
  const queue = (tickets ?? []).filter((t) => statusOf(t) === "open").sort((a, b) => openedAt(a) - openedAt(b));
  const oldest = queue[0];
  const late = queue.filter((t) => isLate(t, now)).length;
  const reply = medianReply(tickets ?? []);
  // Sem resposta não é "zerado": nada fica verde antes da hora.
  const unknown = failed ? "—" : "…";
  const known = !!tickets;
  const clear = known && queue.length === 0;
  const worst = oldest ? heatOf(waitOf(oldest, now)) : "ok";

  return (
    <div className={cn("-mx-4 space-y-3 border-b border-border bg-background/95 px-4 pb-3 backdrop-blur md:-mx-6 md:px-6 lg:sticky lg:top-[var(--gestao-header,3.5rem)] lg:z-10 lg:pt-3", hidden && "hidden lg:block")}>
      <div className="flex flex-wrap items-center gap-2">
        <h1 className="mr-auto text-2xl font-bold tracking-tight">Suporte</h1>
        <div className="relative w-full sm:w-72">
          <Search aria-hidden className="absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground" />
          <input className={cn(inputClass, "pl-9")} aria-label="Buscar chamado" placeholder="Cliente ou assunto" value={search} onChange={(e) => onSearch(e.target.value)} />
        </div>
        {oldest && <Btn onClick={() => onOpen(oldest)}><Play className="size-4 fill-current" /> Atender o próximo</Btn>}
        {clear && (
          <span className="flex items-center gap-1.5 rounded-lg bg-emerald-500/15 px-3 py-2 text-sm font-semibold text-emerald-500">
            <CheckCircle2 className="size-4" /> Fila limpa
          </span>
        )}
      </div>

      <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
        <Metric label="Na fila" value={known ? queue.length : unknown} tone={known ? worst : undefined} active={filter === "open"} onClick={() => onFilter("open")} />
        <Metric label={`Há +${LATE_HOURS}h`} value={known ? late : unknown} tone={known ? (late ? "late" : "ok") : undefined} active={filter === "late"} onClick={() => onFilter("late")} />
        <Metric label="Mais antigo" value={!known ? unknown : oldest ? age(waitOf(oldest, now)) : "—"} tone={oldest ? worst : undefined} onClick={oldest ? () => onOpen(oldest) : undefined} />
        <Metric label="Resposta média" value={!known ? unknown : reply === null ? "—" : age(reply)} />
      </div>

      <div aria-hidden className="flex h-1.5 overflow-hidden rounded-full bg-muted">
        {clear && <span className="w-full bg-emerald-500" />}
        {queue.length > 0 && (["late", "warn", "ok"] as const).map((heat) => {
          const count = queue.filter((t) => heatOf(waitOf(t, now)) === heat).length;
          return count ? <span key={heat} className={HEAT[heat].bar} style={{ width: `${(count / queue.length) * 100}%` }} /> : null;
        })}
      </div>

      <Chips
        options={{ open: known ? `Fila (${queue.length})` : "Fila", answered: "Respondidos", closed: "Encerrados", all: "Todos" }}
        value={filter}
        onChange={(v) => onFilter(v as Filter)}
      />
    </div>
  );
}
