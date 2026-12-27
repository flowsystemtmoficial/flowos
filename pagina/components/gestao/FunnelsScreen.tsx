"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { bottleneck, copyFunnel, newStage, parseFunnel, realSales, STATUS, STATUS_COLOR, STRATEGIES, toPayload, type Funnel } from "@/lib/gestao/funnel";
import { INFRA_KEY, useAln } from "@/lib/gestao/queries";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card, Empty, Field, Modal, Page, Pill, QueryState, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { Chips, Kpi } from "./parts";
import { P } from "@/lib/gestao/product";

export function FunnelsScreen() {
  const q = useAln<Record<string, unknown>[]>("listFunis");
  const [status, setStatus] = useState("");
  const [creating, setCreating] = useState(false);
  const { busy, run } = useAction();
  const all = (q.data ?? []).map(parseFunnel);
  const models = all.filter((f) => f.kind === "modelo");
  const own = all.filter((f) => f.kind !== "modelo" && f.infra === INFRA_KEY);
  const visible = own.filter((f) => !status || f.status === status);
  const sum = (v: (f: Funnel) => number) => visible.reduce((a, f) => a + v(f), 0);

  return (
    <Page title={`${P.name} · Funil de Vendas`} subtitle="Funis ligados a esta infraestrutura." actions={<Btn onClick={() => setCreating(true)}>Novo funil</Btn>}>
      <QueryState q={q} />
      {q.data && (
        <>
          {own.length > 0 && (
            <>
              <Chips options={{ "": "Todos", ...STATUS }} value={status} onChange={setStatus} />
              <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
                <Kpi label="Vendas (real / meta)" value={`${Math.round(sum(realSales))} / ${Math.round(sum((f) => f.vendas))}`} />
                <Kpi label="Receita real" value={money(sum((f) => realSales(f) * f.ticket))} />
                <Kpi label="Receita meta" value={money(sum((f) => f.vendas * f.ticket))} />
                <Kpi label="Investido" value={money(sum((f) => f.investimentoReal))} />
              </div>
            </>
          )}
          {!visible.length && <Empty>{own.length ? "Nenhum funil com esse filtro." : "Nenhum funil ainda. Comece por \"Novo funil\"."}</Empty>}
          {visible.map((f) => {
            const worst = bottleneck(f);
            return (
              <Link key={f.id} href={`/gestao/funil-de-vendas/${f.id}`} className="block">
                <Card className="flex items-center justify-between gap-3">
                  <div>
                    <div className="font-bold">{f.nome}</div>
                    <div className="text-xs text-muted-foreground">
                      {[
                        STRATEGIES[f.estrategia]?.nome ?? "Personalizada",
                        `${Math.round(realSales(f))}/${Math.round(f.vendas)} vendas`,
                        f.dataD && `Dia D ${f.dataD.split("-").reverse().join("/")}`,
                        worst != null && `⚠ gargalo em ${f.etapas[worst].nome}`,
                      ].filter(Boolean).join(" · ")}
                    </div>
                  </div>
                  <Pill color={STATUS_COLOR[f.status]}>{STATUS[f.status]}</Pill>
                </Card>
              </Link>
            );
          })}
          {models.length > 0 && (
            <Card className="space-y-2">
              <h2 className="font-bold">Minhas estratégias</h2>
              {models.map((m) => (
                <div key={m.id} className="flex flex-wrap items-center justify-between gap-2 border-t border-border pt-2">
                  <div>
                    <div className="text-sm font-semibold">{m.nome}</div>
                    <div className="text-xs text-muted-foreground">{m.etapas.map((e) => e.nome).join(" → ")}</div>
                  </div>
                  <div className="flex gap-2">
                    <Link href={`/gestao/funil-de-vendas/${m.id}`}><Btn variant="ghost">Editar</Btn></Link>
                    <Btn variant="danger" disabled={busy}
                      onClick={() => window.confirm(`Excluir a estratégia "${m.nome}"?\n\nOs funis criados com ela continuam.`)
                        && void run(() => mutate("alinhamento:deleteFunil", { id: m.id }), "Estratégia excluída.")}>
                      Excluir
                    </Btn>
                  </div>
                </div>
              ))}
            </Card>
          )}
        </>
      )}
      {creating && <NewFunnel models={models} onClose={() => setCreating(false)} />}
    </Page>
  );
}

function NewFunnel({ models, onClose }: { models: Funnel[]; onClose: () => void }) {
  const router = useRouter();
  const [strategy, setStrategy] = useState("webinario");
  const [name, setName] = useState("");
  const [dataD, setDataD] = useState("");
  const { busy, run } = useAction();

  const create = async (e: React.FormEvent) => {
    e.preventDefault();
    const ready = STRATEGIES[strategy];
    const model = models.find((m) => m.id === strategy);
    const nome = name.trim() || ready?.nome || model?.nome || "Novo funil";
    const funnel: Funnel = model
      ? copyFunnel(model, { nome, infra: INFRA_KEY, dataD })
      : {
          ...parseFunnel({}), nome, infra: INFRA_KEY, dataD, estrategia: ready ? strategy : "custom", descricao: ready?.descricao ?? "",
          etapas: ready?.etapas() ?? [newStage("Primeira etapa")],
        };
    const saved = await run(() => mutate<{ id: string }>("alinhamento:saveFunil", toPayload(funnel)), "Funil criado.");
    if (saved) router.push(`/gestao/funil-de-vendas/${saved.id}`);
  };

  return (
    <Modal open onClose={onClose} title="Novo funil">
      <form className="space-y-3" onSubmit={create}>
        <Field label="Estratégia">
          <Select value={strategy} onChange={(e) => setStrategy(e.target.value)} options={{
            ...Object.fromEntries(Object.entries(STRATEGIES).map(([k, s]) => [k, s.nome])),
            ...Object.fromEntries(models.map((m) => [m.id, `★ ${m.nome}`])),
            custom: "Do zero",
          }} />
        </Field>
        {STRATEGIES[strategy] && <p className="text-xs text-muted-foreground">{STRATEGIES[strategy].descricao}</p>}
        <Field label="Nome (opcional)"><input className={inputClass} value={name} onChange={(e) => setName(e.target.value)} /></Field>
        <Field label="Dia D (opcional)"><input type="date" className={inputClass} value={dataD} onChange={(e) => setDataD(e.target.value)} /></Field>
        <Btn type="submit" loading={busy}>Criar</Btn>
      </form>
    </Modal>
  );
}
