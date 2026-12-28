"use client";

// Concorrentes (Sala de Guerra): orquestra o placar, o mapa, as cartas, o arsenal e o dossiê.
import { MotionConfig } from "motion/react";
import { useState } from "react";
import { toast } from "sonner";
import { useWorkspace, type Market } from "@/lib/gestao/business";
import { useAln } from "@/lib/gestao/queries";
import { addPlayers, competitorsPrompt, importCompetitors } from "@/lib/gestao/prompts/mapping";
import { AiButton } from "./AiTools";
import { competitorMap, focusNiche, list, marketMap, nichePersonas, obj, saveCompetitors, str, type Obj } from "@/lib/gestao/mapping";
import { Btn, inputClass } from "@/components/imobgrowth/app/ui";
import { MarketPage, useSave } from "./mapping-parts";
import { Battlefield } from "./competitors/Battlefield";
import { Briefing } from "./competitors/Briefing";
import { Dossier } from "./competitors/Dossier";
import { Matrix, type ZoneFilter } from "./competitors/Matrix";
import { Rivals } from "./competitors/Rivals";
import { byThreat, ourArsenal, toRival, toRow, type Row, type State } from "./competitors/model";

export function CompetitorsScreen() {
  return (
    <MarketPage title="Concorrentes" subtitle="Onde eles deixam brecha">
      {(market) => (
        <MotionConfig reducedMotion="user">
          <InfraCompetitors market={market} />
        </MotionConfig>
      )}
    </MarketPage>
  );
}

function InfraCompetitors({ market }: { market: Market }) {
  // A mesma persona que a tela de Personas abre por padrão.
  const infraId = useWorkspace().data?.infra?.id;
  const personas = useAln<{ personas?: Obj[] }>("listBusiness").data?.personas;
  return <CompetitorsRoom market={market} persona={nichePersonas(personas, infraId, focusNiche(market))[0]} />;
}

export function CompetitorsRoom({ market, persona }: { market: Market; persona?: Obj }) {
  const { busy, save } = useSave();
  const [selected, setSelected] = useState<string | null>(null);
  const [name, setName] = useState("");
  const [filter, setFilter] = useState<ZoneFilter>("todas");
  const map = competitorMap(market.details ?? {});
  const competitors = list(map.concorrentes);
  const features = list(map.funcionalidades);
  const rivals = competitors.map((c) => toRival(c, features)).sort(byThreat);
  const rows = features.map((f) => toRow(f, competitors));
  const put = (patch: Obj, ok?: string) => save(() => saveCompetitors(market, { ...map, ...patch }), ok);
  const update = (target: Obj, patch: Obj) => put({ concorrentes: competitors.map((c) => (c === target ? { ...c, ...patch } : c)) });
  const exists = (value: string) => competitors.some((c) => str(c.nome).toLowerCase() === value.toLowerCase());
  const setOurs = (row: Row, state: State) => void put({ funcionalidades: features.map((f) => (f === row.raw ? { ...f, nos: state } : f)) });
  const current = rivals.find((r) => r.name === selected);
  const players = list(marketMap(market.details ?? {}).players);

  const add = async (e: React.FormEvent) => {
    e.preventDefault();
    const nome = name.trim();
    if (!nome) return;
    if (exists(nome)) return void toast.error("Esse concorrente já está cadastrado.");
    if (await put({ concorrentes: [...competitors, { nome }] })) {
      setName("");
      setSelected(nome);
    }
  };

  if (current) {
    return (
      <Dossier key={current.name} rival={current} features={features} busy={busy} onBack={() => setSelected(null)}
        onRemove={async () => {
          if (!window.confirm(`Remover ${current.name}?`)) return;
          if (await put({ concorrentes: competitors.filter((c) => c !== current.raw) }, "Concorrente removido.")) setSelected(null);
        }}
        onUpdate={(patch) => update(current.raw, patch)}
        onRename={async (v) => {
          const nome = str(v.nome);
          if (!nome || (nome.toLowerCase() !== current.name.toLowerCase() && exists(nome))) {
            toast.error("Nome vazio ou já usado.");
            return false;
          }
          const ok = await update(current.raw, v);
          if (ok) setSelected(nome);
          return ok;
        }} />
    );
  }

  return (
    <>
      <div className="flex flex-wrap gap-2">
        <AiButton title="Prompt dos concorrentes" allowReplace prompt={() => competitorsPrompt(market, persona, competitors.map((c) => str(c.nome)))}
          onImport={async (text, replace) => {
            await saveCompetitors(market, importCompetitors(map, text, replace));
            return "Concorrentes importados.";
          }} />
        {!!players.length && (
          <Btn variant="ghost" loading={busy} onClick={() => void put(addPlayers(map, players), "Players do Mercado adicionados.")}>Puxar players do Mercado</Btn>
        )}
        <form className="flex min-w-64 flex-1 gap-2" onSubmit={add}>
          <input className={inputClass} placeholder="Novo concorrente" aria-label="Novo concorrente" value={name} onChange={(e) => setName(e.target.value)} />
          <Btn type="submit" loading={busy}>Adicionar</Btn>
        </form>
      </div>

      <Briefing rivals={rivals} rows={rows} busy={busy} onAnswer={setOurs} onOpen={setSelected}
        onZone={(zone) => {
          setFilter(zone);
          document.getElementById("arsenal")?.scrollIntoView({ behavior: "smooth" });
        }} />

      {!!rivals.length && <Battlefield rivals={rivals} ours={ourArsenal(features)} onOpen={setSelected} />}

      <Rivals rivals={rivals} onOpen={setSelected} />

      <Matrix rows={rows} rivals={rivals} filter={filter} onFilter={setFilter} busy={busy} onOpen={setSelected}
        onAdd={async (nome) => {
          if (!nome || features.some((f) => str(f.nome).toLowerCase() === nome.toLowerCase())) return false;
          const ok = await put({ funcionalidades: [...features, { nome, nos: "" }] });
          if (ok) setFilter("todas");
          return ok;
        }}
        onRemove={(row) => {
          if (window.confirm(`Remover "${row.name}"?`)) void put({ funcionalidades: features.filter((f) => f !== row.raw) });
        }}
        onOurs={setOurs}
        onTheirs={(rival, row, state) => void update(rival.raw, { funcionalidades: { ...obj(rival.raw.funcionalidades), [row.key]: state } })} />
    </>
  );
}
