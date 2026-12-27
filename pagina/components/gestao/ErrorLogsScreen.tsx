"use client";

import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { toast } from "sonner";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { cn } from "@/lib/utils";
import { Btn, Card, Empty, Page, Pill, QueryState, Select, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { Chips } from "./parts";
import { SOURCES, when, type ErrorLog } from "./product";
import { P } from "@/lib/gestao/product";

const TYPES = { "": "Todos tipos", native: "NATIVE", flutter: "FLUTTER", api: "API", js: "JS" };

export function ErrorLogsScreen() {
  const [status, setStatus] = useState("open");
  const [search, setSearch] = useState("");
  const [source, setSource] = useState("all");
  const [type, setType] = useState("");
  const [sort, setSort] = useState("recent");
  const [selected, setSelected] = useState<string | null>(null);
  const [org, setOrg] = useState("");
  const q = useQuery({
    queryKey: ["app_errors", status, search, source, type, sort],
    queryFn: () =>
      query<ErrorLog[]>("app_errors:list", {
        status, search: search.trim(), sourceApp: source, sort,
        ...(source === "all" ? { sourceApps: Object.keys(SOURCES) } : {}),
        ...(type ? { errorType: type } : {}),
      }),
    refetchInterval: 15_000,
  });
  // Organizações que aparecem nos próprios logs (a lista do app antigo era a de academias do FitFlow).
  const orgOf = (l: ErrorLog) => String(l.organizationName ?? l.organizationSlug ?? "");
  const orgs = [...new Set([...(q.data ?? []).map(orgOf), org].filter(Boolean))].sort();
  const logs = (q.data ?? []).filter((l) => !org || orgOf(l) === org);
  const current = logs.find((l) => l._id === selected)?._id ?? logs[0]?._id;

  return (
    <Page title={`Logs de Erros · ${P.name}`} subtitle={`Exceções, crashes e stack traces do app, do web e dos sites ${P.name}`}>
      <Chips options={{ open: "Abertos", resolved: "Resolvidos", ignored: "Ignorados", all: "Todos" }} value={status} onChange={setStatus} />
      <div className="grid gap-2 sm:grid-cols-[1fr_auto_auto_auto]">
        <input className={inputClass} placeholder="Buscar nos erros" value={search} onChange={(e) => setSearch(e.target.value)} />
        <Select options={{ all: "Todos", ...SOURCES }} value={source} onChange={(e) => setSource(e.target.value)} />
        <Select options={TYPES} value={type} onChange={(e) => setType(e.target.value)} />
        <Select options={{ recent: "Mais recentes", count: "Mais ocorrências" }} value={sort} onChange={(e) => setSort(e.target.value)} />
      </div>
      {orgs.length > 0 && (
        <Select aria-label="Organização" placeholder="Todas as organizações" options={Object.fromEntries(orgs.map((o) => [o, o]))} value={org} onChange={(e) => setOrg(e.target.value)} />
      )}
      <QueryState q={q} />
      {q.data && logs.length === 0 && <Empty>Nenhum erro aqui. 🎉</Empty>}
      {logs.length > 0 && (
        <div className="grid items-start gap-3 lg:grid-cols-[22rem_1fr]">
          <div className="max-h-[70vh] space-y-2 overflow-y-auto">
            {logs.map((l) => (
              <button key={l._id} type="button" onClick={() => setSelected(l._id)} aria-pressed={l._id === current}
                className={cn("w-full cursor-pointer rounded-xl border p-3 text-left", l._id === current ? "border-primary bg-primary/10" : "border-border hover:bg-muted")}>
                <div className="line-clamp-2 break-all text-sm font-semibold">{l.message}</div>
                <div className="mt-1 text-xs text-muted-foreground">
                  {SOURCES[l.sourceApp ?? ""] ?? l.sourceApp} · {(l.errorType || "flutter").toUpperCase()} · {l.occurrenceCount ?? 1}× · {when(l.lastSeenAt)}
                </div>
              </button>
            ))}
          </div>
          {current && <Detail id={current} />}
        </div>
      )}
    </Page>
  );
}

function Detail({ id }: { id: string }) {
  const q = useQuery({ queryKey: ["app_errors:get", id], queryFn: () => query<ErrorLog>("app_errors:get", { id }) });
  const { busy, run } = useAction();
  const log = q.data;
  if (!log) return <QueryState q={q} />;

  const app = SOURCES[log.sourceApp ?? ""] ?? log.sourceApp ?? "-";
  const type = log.errorType ?? "";
  const stack = log.stack || "(sem stack trace)";
  const crumbs = typeof log.breadcrumbs === "string" ? log.breadcrumbs : JSON.stringify(log.breadcrumbs ?? [], null, 2);
  const device = [log.platform, log.osVersion, log.deviceModel, log.screenSize].filter(Boolean).join(" ");

  const resolveSimilar = () => {
    if (!window.confirm(`Resolver todos iguais?\n\nTodos os incidentes ABERTOS de ${app}, tipo ${type.toUpperCase()}, com a mesma mensagem serão marcados como resolvidos.`)) return;
    void run(async () => {
      const res = await mutate<{ updated?: number }>("app_errors:resolveMany", {
        sourceApp: log.sourceApp, errorType: type, messageContains: (log.message ?? "").slice(0, 120), status: "resolved",
      });
      toast.success(`${res?.updated ?? 0} incidente(s) resolvido(s).`);
    });
  };

  const aiPrompt = () => `Preciso corrigir um erro em produção no FlowOS (monorepo Flutter + Node.js).
Encontre a causa raiz no código, explique em poucas linhas e aplique a correção mínima.

App: ${app} (${log.appName ?? "-"} ${log.appVersion ?? ""})
Tipo: ${type || "-"} | Ocorrências: ${log.occurrenceCount ?? 1}
Rota/tela: ${log.currentRoute ?? "-"}
Dispositivo: ${device}

Erro:
${log.message}

Stack trace:
${stack}`;

  const dump = () => `FlowOS Error #${log._id}
app: ${app} (${log.appName} ${log.appVersion})
type: ${type} | status: ${log.status} | count: ${log.occurrenceCount}
when: ${log.lastSeenAt}
user: ${log.userEmail ?? "anônimo"} (${log.userRole ?? "-"})
org: ${log.organizationName ?? log.organizationSlug ?? "-"}
route: ${log.currentRoute ?? "-"}
device: ${device}
--- message ---
${log.message}
--- stack ---
${stack}
--- breadcrumbs ---
${crumbs}`;

  return (
    <Card className="min-w-0 space-y-3">
      <div className="flex flex-wrap gap-2">
        <Pill color="#0EA5E9">{app}</Pill>
        <Pill>{(type || "flutter").toUpperCase()}</Pill>
        <Pill color={log.status === "open" ? "#F59E0B" : "#10B981"}>{log.status === "open" ? "ABERTO" : log.status === "ignored" ? "IGNORADO" : "RESOLVIDO"}</Pill>
        <Pill>{log.occurrenceCount ?? 1} ocorrências</Pill>
      </div>
      <p className="whitespace-pre-wrap break-all text-sm font-semibold">{log.message}</p>
      <div className="text-xs text-muted-foreground">
        {when(log.lastSeenAt)} · {log.userEmail ?? "anônimo"} · {log.organizationName ?? log.organizationSlug ?? "-"} · {log.currentRoute ?? "-"} · {device}
      </div>
      <div className="flex flex-wrap gap-2">
        {log.status === "open" && (
          <>
            <Btn loading={busy} onClick={() => void run(() => mutate("app_errors:resolve", { id }), "Incidente marcado como resolvido.")}>Resolver</Btn>
            <Btn variant="ghost" disabled={busy} onClick={() => void run(() => mutate("app_errors:setStatus", { id, status: "ignored" }), "Incidente ignorado.")}>Ignorar</Btn>
            {log.message && <Btn variant="ghost" disabled={busy} onClick={resolveSimilar}>Resolver iguais</Btn>}
          </>
        )}
        <Btn variant="ghost" onClick={() => void copy(aiPrompt(), (m) => toast.success(m))}>Copiar prompt para IA</Btn>
        <Btn variant="ghost" onClick={() => void copy(dump(), (m) => toast.success(m))}>Copiar dump</Btn>
      </div>
      <pre className="max-h-96 overflow-auto rounded-lg bg-muted p-3 text-xs">{stack}</pre>
      <details className="text-xs">
        <summary className="cursor-pointer text-muted-foreground">Breadcrumbs</summary>
        <pre className="mt-2 max-h-64 overflow-auto rounded-lg bg-muted p-3">{crumbs}</pre>
      </details>
    </Card>
  );
}
