"use client";

import { MotionConfig } from "motion/react";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { copyFunnel, newStage, parseFunnel, STATUS, STRATEGIES, toPayload, type Funnel } from "@/lib/gestao/funnel";
import { INFRA_KEY, useAln } from "@/lib/gestao/queries";
import { Btn, Field, Modal, Page, QueryState, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { Arsenal } from "./funnels/Arsenal";
import { Hero } from "./funnels/Hero";
import { Machine } from "./funnels/Machine";
import { Chips } from "./parts";
import { P } from "@/lib/gestao/product";
import { obj } from "@/lib/gestao/mapping";
import { usePositioning } from "@/lib/gestao/positioning";
import { funnelsPrompt, parseFunnels } from "@/lib/gestao/prompts/funnel";
import { AiButton } from "./AiTools";

/** Cria funis em rascunho a partir do Mapeamento e do Posicionamento. */
function AiFunnels({ existing }: { existing: string[] }) {
  const { ws, ready, personaRecord, offers, brand, manual } = usePositioning();
  if (!ready) return null;

  const prompt = () => funnelsPrompt({
    market: ws.data?.market, persona: personaRecord, offer: offers.find((o) => o.status === "ativa") ?? offers[0],
    mechanism: obj(ws.data?.infra?.primary_kpi).unique_mechanism, brand, manual, existing,
  });

  const importIt = async (text: string) => {
    const funnels = parseFunnels(text, INFRA_KEY);
    for (const f of funnels) await mutate("alinhamento:saveFunil", toPayload(f));
    return funnels.length === 1 ? "1 funil criado." : `${funnels.length} funis criados.`;
  };

  return <AiButton title="Prompt para criar funis" label="Prompt IA: criar funis" prompt={prompt} onImport={importIt} />;
}

export function FunnelsScreen() {
  const q = useAln<Record<string, unknown>[]>("listFunis");
  const [status, setStatus] = useState("");
  const [creating, setCreating] = useState<string | null>(null); // estratégia inicial do "Novo funil"
  const all = (q.data ?? []).map(parseFunnel);
  const models = all.filter((f) => f.kind === "modelo");
  const own = all.filter((f) => f.kind !== "modelo" && f.infra === INFRA_KEY);
  const visible = own.filter((f) => !status || f.status === status);

  return (
    <Page title={`${P.name} · Funil de Vendas`} subtitle="Sua máquina de receita: atrair, vender e reter." actions={(
      <div className="flex flex-wrap gap-2">
        {q.data && <AiFunnels existing={own.map((f) => f.nome)} />}
        <Btn onClick={() => setCreating("webinario")}>Novo funil</Btn>
      </div>
    )}>
      <QueryState q={q} />
      {q.data && (
        <MotionConfig reducedMotion="user">
          <div className="space-y-5">
            <Hero funnels={own} visible={visible} onCreate={() => setCreating("prospeccao")} />
            {own.length > 0 && <Chips options={{ "": "Todos", ...STATUS }} value={status} onChange={setStatus} />}
            <Machine funnels={own} visible={visible} onCreate={setCreating} />
            <Arsenal models={models} onCreate={setCreating} />
          </div>
        </MotionConfig>
      )}
      {creating && <NewFunnel initial={creating} models={models} onClose={() => setCreating(null)} />}
    </Page>
  );
}

function NewFunnel({ initial, models, onClose }: { initial: string; models: Funnel[]; onClose: () => void }) {
  const router = useRouter();
  const [strategy, setStrategy] = useState(initial);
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
