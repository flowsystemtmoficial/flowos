"use client";

// Editor de um funil (ou estratégia própria). As mudanças são salvas sozinhas.
import { useQueryClient } from "@tanstack/react-query";
import { TriangleAlert } from "lucide-react";
import { MotionConfig } from "motion/react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { Fragment, useCallback, useEffect, useRef, useState } from "react";
import { toast } from "sonner";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toField } from "@/lib/gestao/business";
import {
  aiPrompt, bottleneck, copyFunnel, countdown, daysToD, importAi, newStage, parseFunnel, realRate, realSales, saleIndex, stageDate, STATUS,
  strategyColor, STRATEGIES, targets, toPayload, type Funnel, type Stage,
} from "@/lib/gestao/funnel";
import { INFRA_KEY, useAln } from "@/lib/gestao/queries";
import { useRegionBlock } from "@/lib/gestao/regiao";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card, Field, Modal, Page, QueryState, Select, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { FunnelShape } from "./funnels/Shape";
import { NumberField, StagePanel } from "./funnels/StagePanel";
import { Kicker } from "./market/parts";
import { P } from "@/lib/gestao/product";

const br = (d: string) => d.split("-").reverse().join("/");
const pct = (v: number) => `${v.toFixed(1).replace(".", ",")}%`;

export function FunnelDetailScreen({ id }: { id: string }) {
  const q = useAln<Record<string, unknown>[]>("listFunis");
  const all = (q.data ?? []).map(parseFunnel);
  const funnel = all.find((f) => f.id === id);
  return (
    <Page title={`${P.name} · Funil`} actions={<Link href="/gestao/funil-de-vendas"><Btn variant="ghost">Voltar</Btn></Link>}>
      <QueryState q={q} />
      {q.data && !funnel && <p className="text-sm text-muted-foreground">Funil não encontrado.</p>}
      {funnel && <Editor key={id} initial={funnel} others={all.filter((f) => f.kind !== "modelo" && f.id !== id)} />}
    </Page>
  );
}

function Editor({ initial, others }: { initial: Funnel; others: Funnel[] }) {
  const router = useRouter();
  const client = useQueryClient();
  const [f, setF] = useState(initial);
  const [version, setVersion] = useState(0); // remonta os campos quando o conteúdo vem de fora
  const [failed, setFailed] = useState(false);
  const [ai, setAi] = useState(false);
  // Abre no gargalo, se houver.
  const [selected, setSelected] = useState(() => (initial.kind === "modelo" ? 0 : bottleneck(initial) ?? 0));
  const { busy, run } = useAction();
  const latest = useRef(initial);
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const queue = useRef<Promise<unknown>>(Promise.resolve());

  // Em fila, para uma gravação antiga não chegar depois da nova.
  const save = useCallback(() => {
    if (timer.current) clearTimeout(timer.current);
    timer.current = null;
    const data = latest.current;
    queue.current = queue.current.then(async () => {
      try {
        await mutate("alinhamento:saveFunil", toPayload(data));
        setFailed(false);
        await client.invalidateQueries({ queryKey: ["alinhamento", "listFunis"] });
      } catch {
        setFailed(true);
      }
    });
    return queue.current;
  }, [client]);

  useEffect(() => () => {
    if (timer.current) void save();
  }, [save]);

  const update = (patch: Partial<Funnel>) => {
    latest.current = { ...latest.current, ...patch };
    setF(latest.current);
    if (timer.current) clearTimeout(timer.current);
    timer.current = setTimeout(() => void save(), 900);
  };
  const stage = (i: number, patch: Partial<Stage>) => update({ etapas: latest.current.etapas.map((e, j) => (j === i ? { ...e, ...patch } : e)) });
  const move = (i: number, delta: number) => {
    const etapas = [...latest.current.etapas];
    etapas.splice(i + delta, 0, ...etapas.splice(i, 1));
    update({ etapas });
    setSelected(i + delta);
  };

  const isModel = f.kind === "modelo";
  const goals = targets(f);
  const worst = isModel ? null : bottleneck(f);
  const lead = f.etapas.findIndex((e) => e.lead);
  const leads = lead < 0 ? null : goals[lead];
  const sales = realSales(f);
  const per = (total: number, n: number | null) => (total > 0 && n && n > 0 ? money(total / n) : "—");
  const roas = (revenue: number, spent: number) => (spent > 0 ? `${(revenue / spent).toFixed(1).replace(".", ",")}x` : "—");

  const createFrom = async (next: Funnel, message: string, openIt = true) => {
    const saved = await run(() => mutate<{ id: string }>("alinhamento:saveFunil", toPayload(next)), message);
    if (saved && openIt) router.push(`/gestao/funil-de-vendas/${saved.id}`);
  };

  const remove = async () => {
    if (!window.confirm(`Excluir "${f.nome}"?\n\nNão dá para desfazer. As tarefas já geradas continuam.`)) return;
    if (timer.current) clearTimeout(timer.current);
    timer.current = null;
    await queue.current;
    const ok = await run(async () => (await mutate("alinhamento:deleteFunil", { id: f.id }), true), "Funil excluído.");
    if (ok) router.push("/gestao/funil-de-vendas");
  };

  const createTasks = async () => {
    if (!f.dataD) return window.alert("Defina o dia D antes de gerar as tarefas.");
    const pending = f.etapas.filter((e) => !e.tarefa);
    if (!pending.length) return window.alert("Todas as etapas já têm tarefa.");
    const done: string[] = [];
    await run(async () => {
      try {
        for (const e of pending) {
          const first = e.checklist.find((c) => !c.ok);
          await mutate("alinhamento:addRegistro", {
            tipo: "tarefa", titulo: `${e.nome} · ${f.nome}`, vital: true, tipoTarefa: "operacional", statusTarefa: "a_fazer",
            dataPrevista: stageDate(f, e), ...(first ? { primeiroPasso: first.t } : {}), notaRapida: P.tag,
          });
          done.push(e.id);
        }
      } finally {
        // Marca o que já foi criado, mesmo se parar no meio, para não duplicar.
        if (done.length) {
          update({ etapas: latest.current.etapas.map((e) => (done.includes(e.id) ? { ...e, tarefa: true } : e)) });
          await save();
        }
      }
    }, `${pending.length} tarefas criadas nas Tarefas do ${P.name}.`);
  };

  const text = (label: string, value: string, onChange: (v: string) => void, rows = 1) => (
    <Field label={label}>
      {rows > 1
        ? <textarea className={inputClass} rows={rows} value={value} onChange={(e) => onChange(e.target.value)} />
        : <input className={inputClass} value={value} onChange={(e) => onChange(e.target.value)} />}
    </Field>
  );

  const current = Math.min(selected, f.etapas.length - 1);
  const color = strategyColor(f);
  const days = daysToD(f);
  const saleAt = saleIndex(f);
  const today = new Date().toLocaleDateString("sv-SE");
  const timeline = [...f.etapas].sort((a, b) => a.dias - b.dias);
  const upcoming = timeline.findIndex((e) => stageDate(f, e) >= today);
  const todayAt = upcoming < 0 ? timeline.length : upcoming;

  return (
    <MotionConfig reducedMotion="user">
      <div key={version} className="space-y-5">
        <Card className="relative space-y-3 overflow-hidden p-5 md:p-6">
          <div aria-hidden className="pointer-events-none absolute inset-0" style={{ background: `radial-gradient(70% 90% at 15% 0%, ${color}30, transparent 70%)` }} />
          <div aria-hidden className="pointer-events-none absolute inset-x-0 top-0 h-1" style={{ background: color }} />
          <div className="relative space-y-3">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <Kicker>{isModel ? "Estratégia própria" : `Funil · ${STRATEGIES[f.estrategia]?.nome ?? "Personalizada"}`}</Kicker>
              {!isModel && days != null && <span className="rounded-full px-3 py-1 text-sm font-black tabular-nums" style={{ backgroundColor: `${color}30` }}>{countdown(days)}</span>}
            </div>
            <input className={cn(inputClass, "text-xl font-black md:text-2xl")} aria-label="Nome" value={f.nome} onChange={(e) => update({ nome: e.target.value })} />
            {text("A estratégia em poucas palavras", f.descricao, (descricao) => update({ descricao }), 2)}
            {failed && <Btn variant="danger" onClick={() => void save()}>Não salvou. Tentar de novo</Btn>}
            {!isModel && (
              <div className="grid gap-3 sm:grid-cols-2">
                <Field label="Situação"><Select options={STATUS} value={f.status} onChange={(e) => update({ status: e.target.value })} /></Field>
                <Field label="Dia D"><input type="date" className={inputClass} value={f.dataD} onChange={(e) => update({ dataD: e.target.value })} /></Field>
              </div>
            )}
            <div className="flex flex-wrap gap-2">
              {!isModel && <Btn loading={busy} onClick={() => void createTasks()}>Gerar tarefas</Btn>}
              <Btn variant={isModel ? "primary" : "ghost"} onClick={() => setAi(true)}>Gerar prompt de IA</Btn>
              {!isModel && (
                <>
                  <Btn variant="ghost" disabled={busy} onClick={() => {
                    update({ status: "encerrado" });
                    void createFrom(copyFunnel(f, { nome: `${f.nome} (nova edição)`, proximoId: f.proximoId }), "Nova edição criada; a anterior ficou encerrada.");
                  }}>Rodar de novo</Btn>
                  <Btn variant="ghost" disabled={busy} onClick={() => void createFrom(copyFunnel(f, { nome: `${f.nome} (cópia)`, infra: INFRA_KEY }), "Cópia criada.")}>Duplicar</Btn>
                  <Btn variant="ghost" disabled={busy} onClick={() => void createFrom(copyFunnel(f, { kind: "modelo", infra: "" }), "Salvo em Minhas estratégias.", false)}>Salvar como estratégia</Btn>
                </>
              )}
              <Btn variant="danger" className="ml-auto" disabled={busy} onClick={() => void remove()}>Excluir</Btn>
            </div>
          </div>
        </Card>

        {!isModel && (
          <Card className="space-y-4">
            <div>
              <Kicker className="text-primary">Meta reversa</Kicker>
              <p className="text-sm text-muted-foreground">Diga quantas vendas quer: cada etapa mostra quanto precisa entrar.</p>
            </div>
            <div className="grid gap-3 sm:grid-cols-4">
              <NumberField label="Vendas desejadas" value={f.vendas || null} onChange={(v) => update({ vendas: v ?? 0 })} />
              <NumberField label="Ticket (R$)" value={f.ticket || null} onChange={(v) => update({ ticket: v ?? 0 })} />
              <NumberField label="Investimento previsto (R$)" value={f.investimento || null} onChange={(v) => update({ investimento: v ?? 0 })} />
              <NumberField label="Investido de fato (R$)" value={f.investimentoReal || null} onChange={(v) => update({ investimentoReal: v ?? 0 })} />
            </div>
            <dl className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
              {([
                ["Receita (real / meta)", `${money(sales * f.ticket)} / ${money(f.vendas * f.ticket)}`],
                ["Custo por lead previsto", per(f.investimento, leads)],
                ["CAC (real / previsto)", `${per(f.investimentoReal, sales)} / ${per(f.investimento, f.vendas)}`],
                ["ROAS (real / previsto)", `${roas(sales * f.ticket, f.investimentoReal)} / ${roas(f.vendas * f.ticket, f.investimento)}`],
              ] as const).map(([label, value]) => (
                <div key={label} className="rounded-xl border border-border bg-background/50 p-3">
                  <dt className="text-[11px] text-muted-foreground">{label}</dt>
                  <dd className="text-xl font-black tabular-nums">{value}</dd>
                </div>
              ))}
            </dl>
          </Card>
        )}

        {worst != null && (
          <button type="button" onClick={() => setSelected(worst)}
            className="flex w-full cursor-pointer items-center gap-3 rounded-2xl border border-red-500/50 bg-red-500/10 p-4 text-left text-sm font-bold">
            <TriangleAlert aria-hidden className="size-5 shrink-0 text-red-500" />
            <span>Gargalo em &quot;{f.etapas[worst].nome}&quot;: converteu {pct(realRate(f, worst)!)} e o esperado era {toField(f.etapas[worst].taxa)}%. Ataque esta passagem primeiro.</span>
          </button>
        )}

        <div className="grid items-start gap-4 lg:grid-cols-[minmax(0,2fr)_minmax(0,3fr)]">
          <Card className="space-y-3">
            <Kicker className="text-primary">O funil</Kicker>
            <FunnelShape color={color} selected={current} onSelect={setSelected} bands={f.etapas.map((e, i) => {
              const real = realRate(f, i);
              return {
                key: e.id || String(i), label: `${i + 1}. ${e.nome || "Etapa"}`,
                value: [
                  !isModel && goals[i] != null ? `meta ${Math.round(goals[i]!)} ${e.medida}` : e.medida,
                  !isModel && e.real != null && `real ${toField(e.real) || 0}`,
                ].filter(Boolean).join(" · "),
                hint: i === 0 ? "" : [e.fixa == null && e.taxa != null && `${toField(e.taxa)}% esperado`, real != null && `real ${pct(real)}`].filter(Boolean).join(" · "),
                sale: i === saleAt, bad: i === worst,
              };
            })} />
            <Btn variant="ghost" className="w-full" disabled={f.etapas.length >= 30} onClick={() => {
              setSelected(f.etapas.length);
              update({ etapas: [...f.etapas, newStage("Nova etapa")] });
            }}>Adicionar etapa</Btn>
          </Card>
          {current >= 0 && (
            <StagePanel key={f.etapas[current].id || current} f={f} index={current} goal={goals[current]}
              onChange={(patch) => stage(current, patch)}
              onFlag={(k, checked) => update({ etapas: f.etapas.map((o, j) => ({ ...o, [k]: j === current && checked })) })}
              onMove={(delta) => move(current, delta)}
              onRemove={() => {
                setSelected(Math.max(0, current - 1));
                update({ etapas: f.etapas.filter((_, j) => j !== current) });
              }} />
          )}
        </div>

        {!isModel && saleAt >= 0 && f.dataD && (
          <Card className="space-y-3">
            <Kicker className="text-primary">Cronograma</Kicker>
            <ol className="ml-2 border-l-2 border-border">
              {[...timeline, null].map((e, i) => (
                <Fragment key={e?.id || i}>
                  {i === todayAt && (
                    <li className="flex items-center gap-2 py-1 pl-4 text-xs font-black uppercase tracking-wider text-primary">
                      Hoje <span aria-hidden className="h-px flex-1 bg-primary" />
                    </li>
                  )}
                  {e && (
                    <li className="relative flex flex-wrap gap-x-3 py-1.5 pl-4 text-sm">
                      <span aria-hidden className={cn("absolute -left-[5px] top-3 size-2 rounded-full", stageDate(f, e) < today ? "bg-muted-foreground" : "bg-primary")} />
                      <b className="w-12 tabular-nums">D{e.dias >= 0 ? "+" : ""}{e.dias}</b>
                      <span className="w-24 text-muted-foreground">{br(stageDate(f, e))}</span>
                      <span className="flex-1">{e.nome}{e.tarefa ? " ✓" : ""}</span>
                    </li>
                  )}
                </Fragment>
              ))}
            </ol>
          </Card>
        )}

        {!isModel && (
          <Card className="space-y-3">
            <Kicker className="text-primary">Depois do ciclo</Kicker>
            <div className="grid gap-3 md:grid-cols-2">
              {text("O que funcionou", f.funcionou, (funcionou) => update({ funcionou }), 3)}
              {text("O que mudar na próxima", f.mudar, (mudar) => update({ mudar }), 3)}
            </div>
            <Field label="Depois deste funil → (ex.: Renovação)">
              <Select placeholder="Nada definido" options={Object.fromEntries(others.map((o) => [o.id, o.nome]))}
                value={others.some((o) => o.id === f.proximoId) ? f.proximoId : ""} onChange={(e) => update({ proximoId: e.target.value })} />
            </Field>
            {others.some((o) => o.id === f.proximoId) && <Link href={`/gestao/funil-de-vendas/${f.proximoId}`} className="text-sm text-primary">Abrir o próximo funil</Link>}
          </Card>
        )}
        {ai && <AiModal f={f} onClose={() => setAi(false)} onImport={(next) => { update(next); setVersion((v) => v + 1); setAi(false); }} />}
      </div>
    </MotionConfig>
  );
}

function AiModal({ f, onClose, onImport }: { f: Funnel; onClose: () => void; onImport: (next: Funnel) => void }) {
  const [answer, setAnswer] = useState("");
  const [error, setError] = useState("");
  const region = useRegionBlock();
  const apply = (replace: boolean) => {
    try {
      onImport(importAi(f, answer, replace));
    } catch (e) {
      setError(e instanceof SyntaxError ? "O JSON veio incompleto ou inválido." : (e as Error).message);
    }
  };
  return (
    <Modal open onClose={onClose} title={`Melhorar "${f.nome}" com IA`} wide>
      <div className="space-y-3">
        <Btn onClick={() => void copy(region + aiPrompt(f), (m) => toast.success(m))}>Copiar prompt</Btn>
        <Field label="Cole aqui a resposta da IA">
          <textarea className={inputClass} rows={8} value={answer} onChange={(e) => { setAnswer(e.target.value); setError(""); }} />
        </Field>
        {error && <p className="text-sm text-red-500">{error}</p>}
        <div className="flex gap-2">
          <Btn disabled={!answer.trim()} onClick={() => apply(false)}>Completar o que falta</Btn>
          <Btn variant="danger" disabled={!answer.trim()} onClick={() => apply(true)}>Substituir etapas</Btn>
        </div>
      </div>
    </Modal>
  );
}
