"use client";

// Editor de um funil (ou estratégia própria). As mudanças são salvas sozinhas.
import { useQueryClient } from "@tanstack/react-query";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useCallback, useEffect, useRef, useState } from "react";
import { toast } from "sonner";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toField, toNumber } from "@/lib/gestao/business";
import {
  aiPrompt, bottleneck, copyFunnel, importAi, newStage, parseFunnel, realRate, realSales, saleIndex, stageDate, STATUS, STRATEGIES,
  targets, toPayload, type Funnel, type Stage,
} from "@/lib/gestao/funnel";
import { INFRA_KEY, useAln } from "@/lib/gestao/queries";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card, Field, Modal, Page, QueryState, Select, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { Kpi } from "./parts";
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

/** Campo numérico que guarda o texto digitado (vírgula) e devolve número ou null. */
function NumberField({ label, value, onChange }: { label: string; value: number | null; onChange: (v: number | null) => void }) {
  const [text, setText] = useState(value === 0 ? "0" : toField(value));
  return (
    <Field label={label}>
      <input className={inputClass} inputMode="decimal" value={text}
        onChange={(e) => {
          setText(e.target.value);
          const t = e.target.value.trim();
          onChange(t === "" || t === "-" ? null : toNumber(t));
        }} />
    </Field>
  );
}

function Editor({ initial, others }: { initial: Funnel; others: Funnel[] }) {
  const router = useRouter();
  const client = useQueryClient();
  const [f, setF] = useState(initial);
  const [version, setVersion] = useState(0); // remonta os campos quando o conteúdo vem de fora
  const [failed, setFailed] = useState(false);
  const [ai, setAi] = useState(false);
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

  return (
    <div key={version} className="space-y-4">
      <Card className="space-y-3">
        {text(isModel ? "Estratégia" : `Funil · ${STRATEGIES[f.estrategia]?.nome ?? "Personalizada"}`, f.nome, (nome) => update({ nome }))}
        {text("A estratégia em poucas palavras", f.descricao, (descricao) => update({ descricao }), 2)}
        {failed && <Btn variant="danger" onClick={() => void save()}>Não salvou. Tentar de novo</Btn>}
        {!isModel && (
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="Situação"><Select options={STATUS} value={f.status} onChange={(e) => update({ status: e.target.value })} /></Field>
            <Field label="Dia D"><input type="date" className={inputClass} value={f.dataD} onChange={(e) => update({ dataD: e.target.value })} /></Field>
          </div>
        )}
        <div className="flex flex-wrap gap-2">
          <Btn onClick={() => setAi(true)}>Gerar prompt de IA</Btn>
          {!isModel && (
            <>
              <Btn variant="ghost" loading={busy} onClick={() => void createTasks()}>Gerar tarefas</Btn>
              <Btn variant="ghost" disabled={busy} onClick={() => {
                update({ status: "encerrado" });
                void createFrom(copyFunnel(f, { nome: `${f.nome} (nova edição)`, proximoId: f.proximoId }), "Nova edição criada; a anterior ficou encerrada.");
              }}>Rodar de novo</Btn>
              <Btn variant="ghost" disabled={busy} onClick={() => void createFrom(copyFunnel(f, { nome: `${f.nome} (cópia)`, infra: INFRA_KEY }), "Cópia criada.")}>Duplicar</Btn>
              <Btn variant="ghost" disabled={busy} onClick={() => void createFrom(copyFunnel(f, { kind: "modelo", infra: "" }), "Salvo em Minhas estratégias.", false)}>Salvar como estratégia</Btn>
            </>
          )}
          <Btn variant="danger" disabled={busy} onClick={() => void remove()}>Excluir</Btn>
        </div>
      </Card>

      {!isModel && (
        <Card className="space-y-3">
          <h2 className="font-bold">Meta reversa</h2>
          <p className="text-xs text-muted-foreground">Diga quantas vendas quer: cada etapa mostra quanto precisa entrar.</p>
          <div className="grid gap-3 sm:grid-cols-4">
            <NumberField label="Vendas desejadas" value={f.vendas || null} onChange={(v) => update({ vendas: v ?? 0 })} />
            <NumberField label="Ticket (R$)" value={f.ticket || null} onChange={(v) => update({ ticket: v ?? 0 })} />
            <NumberField label="Investimento previsto (R$)" value={f.investimento || null} onChange={(v) => update({ investimento: v ?? 0 })} />
            <NumberField label="Investido de fato (R$)" value={f.investimentoReal || null} onChange={(v) => update({ investimentoReal: v ?? 0 })} />
          </div>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
            <Kpi label="Receita (real / meta)" value={`${money(sales * f.ticket)} / ${money(f.vendas * f.ticket)}`} />
            <Kpi label="Custo por lead previsto" value={per(f.investimento, leads)} />
            <Kpi label="CAC (real / previsto)" value={`${per(f.investimentoReal, sales)} / ${per(f.investimento, f.vendas)}`} />
            <Kpi label="ROAS (real / previsto)" value={`${roas(sales * f.ticket, f.investimentoReal)} / ${roas(f.vendas * f.ticket, f.investimento)}`} />
          </div>
        </Card>
      )}

      {worst != null && (
        <Card className="border-red-500/50 text-sm font-bold">
          Gargalo em &quot;{f.etapas[worst].nome}&quot;: converteu {pct(realRate(f, worst)!)} e o esperado era {toField(f.etapas[worst].taxa)}%. Ataque esta passagem primeiro.
        </Card>
      )}

      {f.etapas.map((e, i) => {
        const real = realRate(f, i);
        return (
          <div key={e.id}>
            {i > 0 && (
              <p className={cn("py-1 text-center text-xs font-bold text-muted-foreground", worst === i && "text-red-500")}>
                ↓ {[e.fixa == null && e.taxa != null && `${toField(e.taxa)}% esperado`, real != null && `real ${pct(real)}`].filter(Boolean).join(" · ")}
              </p>
            )}
            <details className={cn("rounded-xl border border-border bg-card p-3", worst === i && "border-red-500")}>
              <summary className="cursor-pointer text-sm">
                <b>{i + 1}. {e.nome || "Etapa"}</b>
                <span className="text-muted-foreground">
                  {" · "}
                  {[
                    !isModel && goals[i] != null ? `Meta ${Math.round(goals[i]!)} ${e.medida}` : e.medida,
                    !isModel && e.real != null && `real ${toField(e.real) || 0}`,
                    e.checklist.length > 0 && `${e.checklist.filter((c) => c.ok).length}/${e.checklist.length} feitos`,
                    stageDate(f, e) && br(stageDate(f, e)),
                  ].filter(Boolean).join(" · ")}
                </span>
              </summary>
              <div className="mt-3 space-y-3">
                <div className="grid gap-3 sm:grid-cols-3">
                  {text("Nome da etapa", e.nome, (nome) => stage(i, { nome }))}
                  {text("O que se conta", e.medida, (medida) => stage(i, { medida }))}
                  {!isModel && <NumberField label="Número real" value={e.real} onChange={(v) => stage(i, { real: v })} />}
                  {e.fixa == null && <NumberField label="Taxa esperada (%)" value={e.taxa} onChange={(v) => stage(i, { taxa: v == null ? null : Math.min(100, Math.max(0, v)) })} />}
                  <NumberField label="Quantidade fixa" value={e.fixa} onChange={(v) => stage(i, { fixa: v })} />
                  <NumberField label="Dias do dia D (-10, 2)" value={e.dias} onChange={(v) => stage(i, { dias: Math.trunc(Math.min(365, Math.max(-365, v ?? 0))) })} />
                </div>
                <div className="flex flex-wrap gap-4 text-sm">
                  {([["venda", "Aqui entra a venda"], ["lead", "Aqui capta o lead"]] as const).map(([k, label]) => (
                    <label key={k} className="flex cursor-pointer items-center gap-2">
                      <input type="checkbox" className="size-4" checked={e[k]}
                        onChange={(ev) => update({ etapas: f.etapas.map((o, j) => ({ ...o, [k]: j === i && ev.target.checked })) })} />
                      {label}
                    </label>
                  ))}
                </div>
                {e.checklist.map((c, k) => {
                  const list = (next: typeof e.checklist) => stage(i, { checklist: next });
                  return (
                    <div key={k} className="flex items-center gap-2">
                      <input type="checkbox" className="size-4" aria-label="Feito" checked={c.ok} onChange={(ev) => list(e.checklist.map((x, j) => (j === k ? { ...x, ok: ev.target.checked } : x)))} />
                      <input className={inputClass} aria-label="O que fazer" placeholder="O que fazer" value={c.t} onChange={(ev) => list(e.checklist.map((x, j) => (j === k ? { ...x, t: ev.target.value } : x)))} />
                      <Btn variant="ghost" aria-label="Remover item" onClick={() => list(e.checklist.filter((_, j) => j !== k))}>×</Btn>
                    </div>
                  );
                })}
                <Btn variant="ghost" disabled={e.checklist.length >= 20} onClick={() => stage(i, { checklist: [...e.checklist, { t: "", ok: false }] })}>Adicionar item</Btn>
                {text("Link (página, grupo, anúncio…)", e.link, (link) => stage(i, { link }))}
                {text("Copy, roteiro e anotações", e.notas, (notas) => stage(i, { notas }), 4)}
                <div className="flex justify-end gap-2">
                  <Btn variant="ghost" aria-label="Subir" disabled={i === 0} onClick={() => move(i, -1)}>↑</Btn>
                  <Btn variant="ghost" aria-label="Descer" disabled={i === f.etapas.length - 1} onClick={() => move(i, 1)}>↓</Btn>
                  <Btn variant="danger" onClick={() => update({ etapas: f.etapas.filter((_, j) => j !== i) })}>Remover etapa</Btn>
                </div>
              </div>
            </details>
          </div>
        );
      })}
      <Btn variant="ghost" disabled={f.etapas.length >= 30} onClick={() => update({ etapas: [...f.etapas, newStage("Nova etapa")] })}>Adicionar etapa</Btn>
      {!isModel && saleIndex(f) >= 0 && f.dataD && (
        <Card className="space-y-1">
          <h2 className="font-bold">Cronograma</h2>
          {[...f.etapas].sort((a, b) => a.dias - b.dias).map((e) => (
            <div key={e.id} className="flex gap-3 text-sm">
              <b className="w-12">D{e.dias >= 0 ? "+" : ""}{e.dias}</b>
              <span className="w-24 text-muted-foreground">{br(stageDate(f, e))}</span>
              <span className="flex-1">{e.nome}{e.tarefa ? " ✓" : ""}</span>
            </div>
          ))}
        </Card>
      )}
      {!isModel && (
        <Card className="space-y-3">
          <h2 className="font-bold">Depois do ciclo</h2>
          {text("O que funcionou", f.funcionou, (funcionou) => update({ funcionou }), 2)}
          {text("O que mudar na próxima", f.mudar, (mudar) => update({ mudar }), 2)}
          <Field label="Depois deste funil → (ex.: Renovação)">
            <Select placeholder="Nada definido" options={Object.fromEntries(others.map((o) => [o.id, o.nome]))}
              value={others.some((o) => o.id === f.proximoId) ? f.proximoId : ""} onChange={(e) => update({ proximoId: e.target.value })} />
          </Field>
          {others.some((o) => o.id === f.proximoId) && <Link href={`/gestao/funil-de-vendas/${f.proximoId}`} className="text-sm text-primary">Abrir o próximo funil</Link>}
        </Card>
      )}
      {ai && <AiModal f={f} onClose={() => setAi(false)} onImport={(next) => { update(next); setVersion((v) => v + 1); setAi(false); }} />}
    </div>
  );
}

function AiModal({ f, onClose, onImport }: { f: Funnel; onClose: () => void; onImport: (next: Funnel) => void }) {
  const [answer, setAnswer] = useState("");
  const [error, setError] = useState("");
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
        <Btn onClick={() => void copy(aiPrompt(f), (m) => toast.success(m))}>Copiar prompt</Btn>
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
