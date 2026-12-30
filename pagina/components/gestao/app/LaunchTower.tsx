"use client";

// Torre de lançamento: estágio do produto, prontidão, próxima jogada e os três sinais vitais.
import { Rocket } from "lucide-react";
import Link from "next/link";
import type { ReactNode } from "react";
import { useAln } from "@/lib/gestao/queries";
import { isActive, isCanceled, isDemo, useTenants } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { errorsLast24h, type ErrorLog, type useChecklist } from "../product";
import { buildLabel, codeOf, running, versionOf, type useVersions } from "../Versions";
import { DEFAULT_SLUG } from "./Fleet";
import { P } from "@/lib/gestao/product";

const STAGES: [string, string][] = [["ideia", "Ideia"], ["construcao", "Construção"], ["piloto", "Piloto"], ["venda", "À venda"], ["operacao", "Pagantes"]];
/** O que destrava o lançamento vem primeiro. */
const PRIORITY = ["termos", "icone", "onboarding", "push", "analytics", "deeplinks", "play"];
const WEEK = 7 * 86_400_000;

type Props = {
  data: ReturnType<typeof useVersions>;
  errors?: ErrorLog[];
  list: ReturnType<typeof useChecklist>;
  onGenerate: (org: string) => void;
};

export function LaunchTower({ data, errors, list, onGenerate }: Props) {
  const releases = data.releases.data;
  const builds = data.builds.data;
  const devices = data.installs.data;
  const tenants = useTenants().data;
  const perfil = useAln<{ status?: string }>("getAppPerfil", { key: P.key, app: "app" }).data;

  const current = releases?.find((r) => r.slug === DEFAULT_SLUG) ?? releases?.[0];
  const last = builds?.[0];
  const failed = last?.conclusion === "failure" || last?.conclusion === "timed_out";
  const errors24h = errors ? errorsLast24h(errors) : undefined;
  const critical = failed || (errors24h ?? 0) >= 10;
  const health: [string, string] = critical ? ["Precisa de atenção", "#EF4444"]
    : data.installs.error ? ["Medição indisponível", "#94A3B8"]
    : !devices || !errors ? ["Verificando…", "#94A3B8"]
    : devices.length === 0 ? ["Sem sinal ainda", "#94A3B8"]
    : errors.length ? ["Estável, com erros recentes", "#F59E0B"]
    : ["Saudável", "#10B981"];

  const stage = STAGES.findIndex(([key]) => key === perfil?.status);
  const ready = list.total ? list.done / list.total : 0;

  const finished = (builds ?? []).filter((b) => ["success", "failure", "timed_out"].includes(b.conclusion ?? ""));
  const successRate = finished.length ? Math.round((finished.filter((b) => b.conclusion === "success").length / finished.length) * 100) : null;
  const active = (builds ?? []).filter(running).length;
  const forced = releases?.filter((r) => r.force).length;

  const occurrences: Record<string, number> = {};
  for (const e of errors ?? []) if (e.appVersion) occurrences[e.appVersion] = (occurrences[e.appVersion] ?? 0) + (e.occurrenceCount ?? 1);
  const worst = Object.entries(occurrences).sort((a, b) => b[1] - a[1])[0];

  const weekly = devices?.filter((d) => d.lastSeenAt && Date.now() - new Date(d.lastSeenAt).getTime() < WEEK).length;
  const clients = tenants?.filter((t) => !isDemo(t) && isActive(t) && !isCanceled(t));
  const using = devices && clients ? clients.filter((t) => devices.some((d) => d.tenantSlug === t.slug)).length : undefined;

  return (
    <div className="space-y-3">
      <div className="relative overflow-hidden rounded-3xl border border-primary/30 bg-card p-5 md:p-7">
        <div aria-hidden className="pointer-events-none absolute -right-24 -top-32 size-96 rounded-full bg-primary/20 blur-3xl" />
        <div className="relative space-y-6">
          <div className="flex flex-wrap items-start justify-between gap-5">
            <div className="space-y-2">
              <div className="flex flex-wrap items-center gap-2 text-xs font-bold uppercase tracking-widest text-primary">
                Torre de lançamento
                <span className="inline-flex items-center gap-1.5 rounded-full border px-2 py-0.5 normal-case tracking-normal" style={{ color: health[1], borderColor: `${health[1]}55` }}>
                  <span className="size-1.5 rounded-full" style={{ backgroundColor: health[1] }} /> {health[0]}
                </span>
              </div>
              <h1 className="text-3xl font-black tracking-tight md:text-4xl">{P.name} App</h1>
              <p className="text-sm text-muted-foreground">
                {current ? `Versão v${versionOf(current)} (build ${codeOf(current)}) no ar` : releases ? "Nenhuma versão publicada" : "Carregando versão…"}
              </p>
              <div className="flex flex-wrap gap-2 pt-1">
                <Btn onClick={() => onGenerate("")}>Gerar APK</Btn>
              </div>
            </div>
            <Ring value={ready} label={`${list.done}/${list.total}`} />
          </div>

          <div className="space-y-2">
            <ol className="grid grid-cols-5 gap-1.5">
              {STAGES.map(([key, label], i) => (
                <li key={key} aria-current={i === stage ? "step" : undefined} className="space-y-1.5">
                  <div className={cn("h-1.5 rounded-full", i < stage ? "bg-primary/60" : i === stage ? "bg-primary shadow-[0_0_12px] shadow-primary" : "bg-muted")} />
                  <div className={cn("truncate text-xs", i === stage ? "font-bold text-primary" : "text-muted-foreground")}>{label}</div>
                </li>
              ))}
            </ol>
            {perfil && stage < 0 && (
              <p className="text-xs text-muted-foreground">
                {perfil.status === "pausado" ? "Produto pausado." : "Estágio não definido. Preencha em “Sobre o app”, no fim da página."}
              </p>
            )}
          </div>

          <NextMove data={data} errors24h={errors24h} list={list} onGenerate={onGenerate} />
        </div>
      </div>

      <div className="grid gap-3 md:grid-cols-3">
        <Vital title="Distribuição" value={successRate === null ? "—" : `${successRate}%`} unit="dos builds recentes com sucesso">
          {!!finished.length && (
            <div className="flex gap-1" aria-hidden>
              {[...(builds ?? [])].slice(0, 12).reverse().map((b) => (
                <span key={b.runNumber} title={`#${b.runNumber} · ${buildLabel(b)[0]}`} className="h-6 flex-1 rounded-sm" style={{ backgroundColor: buildLabel(b)[1] }} />
              ))}
            </div>
          )}
          <Row label="Último build" value={last ? buildLabel(last)[0] : "—"} color={last ? buildLabel(last)[1] : undefined} />
          {active > 0 && <Row label="Em andamento" value={active} color="#38BDF8" />}
          <Row label="Atualização obrigatória" value={forced === undefined ? "—" : forced ? `${forced} app(s)` : "Nenhuma"} />
        </Vital>
        <Vital title="Saúde" value={errors24h ?? "—"} unit="erros nas últimas 24h" color={errors24h ? "#EF4444" : undefined}>
          <Row label="Erros abertos" value={errors?.length ?? "—"} />
          <Row label="Versão com mais ocorrências" value={worst ? `v${worst[0]} (${worst[1]})` : "—"} />
        </Vital>
        <Vital title="Adoção" value={devices?.length ?? "—"} unit={data.installs.error ? "medição indisponível" : "aparelhos com o app"}>
          <Row label="Ativos em 7 dias" value={weekly ?? "—"} />
          <Row label="Clientes usando" value={using === undefined ? "—" : `${using} de ${clients?.length ?? 0}`} />
        </Vital>
      </div>
    </div>
  );
}

/** A única coisa a fazer agora. A primeira condição que vale ganha. */
function NextMove({ data, errors24h, list, onGenerate }: Pick<Props, "data" | "list" | "onGenerate"> & { errors24h?: number }) {
  const last = data.builds.data?.[0];
  const link = "inline-flex shrink-0 items-center rounded-lg bg-primary px-3.5 py-2 text-sm font-semibold text-primary-foreground hover:opacity-90";
  let title: string;
  let detail: string;
  let action: ReactNode = null;

  const items = list.groups.flatMap(([, group]) => group);
  const pending = PRIORITY.find((id) => list.checks[id] !== 2);
  const item = items.find(([id]) => id === pending);

  if (last?.conclusion === "failure" || last?.conclusion === "timed_out") {
    title = `O build #${last.runNumber} falhou`;
    detail = "Sem build verde não sai versão nova para os clientes.";
    if (last.htmlUrl) action = <a href={last.htmlUrl} target="_blank" rel="noreferrer" className={link}>Abrir logs ↗</a>;
  } else if ((errors24h ?? 0) >= 10) {
    title = `${errors24h} erros nas últimas 24h`;
    detail = "Resolva a falha antes de levar o app a mais gente.";
    action = <Link href="/gestao/suporte/erros" className={link}>Ver erros</Link>;
  } else if (data.installs.data?.length === 0) {
    title = "Ligar a medição de aparelhos";
    detail = "Publique uma versão nova. Quem abrir o app atualizado passa a aparecer em Adoção.";
    action = <Btn className="shrink-0" onClick={() => onGenerate("")}>Gerar APK</Btn>;
  } else if (item) {
    const [id, name, what] = item;
    const started = list.checks[id] === 1;
    title = name;
    detail = what;
    action = <Btn className="shrink-0" onClick={() => list.set(id, started ? 2 : 1)}>{started ? "Concluir" : "Começar"}</Btn>;
  } else {
    title = "Checklist de lançamento completo";
    detail = "Hora de vender: coloque o app na mão de mais clientes.";
  }

  return (
    <div className="flex flex-wrap items-center gap-3 rounded-2xl border border-primary/40 bg-primary/10 p-4">
      <Rocket className="size-6 shrink-0 text-primary" />
      <div className="min-w-0 flex-1 basis-56">
        <div className="text-xs font-bold uppercase tracking-widest text-primary">Próxima jogada</div>
        <div className="font-bold">{title}</div>
        <div className="text-sm text-muted-foreground">{detail}</div>
      </div>
      {action}
    </div>
  );
}

function Ring({ value, label }: { value: number; label: string }) {
  const length = 2 * Math.PI * 52;
  return (
    <div className="relative size-32 shrink-0" role="img" aria-label={`Prontidão para lançar: ${label}`}>
      <svg viewBox="0 0 120 120" className="size-full -rotate-90">
        <circle cx={60} cy={60} r={52} fill="none" strokeWidth={10} className="stroke-muted" />
        <circle cx={60} cy={60} r={52} fill="none" strokeWidth={10} strokeLinecap="round" strokeDasharray={length}
          strokeDashoffset={length * (1 - value)} className="stroke-primary transition-[stroke-dashoffset] duration-700 motion-reduce:transition-none" opacity={value ? 1 : 0} />
      </svg>
      <div className="absolute inset-0 flex flex-col items-center justify-center">
        <span className="text-2xl font-black">{Math.round(value * 100)}%</span>
        <span className="text-xs text-muted-foreground">{label} prontos</span>
      </div>
    </div>
  );
}

function Vital({ title, value, unit, color, children }: { title: string; value: string | number; unit: string; color?: string; children: ReactNode }) {
  return (
    <Card className="space-y-3">
      <div>
        <h2 className="text-xs font-bold uppercase tracking-widest text-muted-foreground">{title}</h2>
        <div className="mt-1 text-3xl font-black" style={color ? { color } : undefined}>{value}</div>
        <div className="text-xs text-muted-foreground">{unit}</div>
      </div>
      {children}
    </Card>
  );
}

function Row({ label, value, color }: { label: string; value: string | number; color?: string }) {
  return (
    <div className="flex items-center justify-between gap-2 border-t border-border pt-2 text-sm">
      <span className="text-muted-foreground">{label}</span>
      <span className="text-right font-semibold" style={color ? { color } : undefined}>{value}</span>
    </div>
  );
}
