"use client";

// Mapa de conexões: o desenho das peças, as jornadas e as ligações.
import { useState } from "react";
import { LAYERS, buildGraph, changeLink, isModuleNode, layerName, saveLinks } from "@/lib/gestao/infra";
import { applyConnections, connectionsPrompt } from "@/lib/gestao/prompts/infra";
import type { Obj } from "@/lib/gestao/mapping";
import { Btn, Card, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { AiButton, ExportButton } from "./AiTools";
import { LinksMap } from "./InfraMap";
import { InfraPage } from "./InfraScreens";
import { Section, useSave } from "./mapping-parts";

export function InfraConnectionsScreen() {
  return (
    <InfraPage title="Mapa de conexões" subtitle="Quem alimenta quem">
      {({ infra, connections, ctx }) => <Connections infra={infra} connections={connections} ctx={ctx} />}
    </InfraPage>
  );
}

function Connections({ infra, connections, ctx }: { infra: Obj; connections: Obj[]; ctx: { infraName: string; mechanism: string; offer: string } }) {
  const { busy, save } = useSave();
  const [link, setLink] = useState({ from: "", to: "", label: "", journey: "" });
  const [selected, setSelected] = useState("");
  const [picked, setPicked] = useState("");
  const graph = buildGraph(infra, connections);
  const node = (id: string) => graph.nodes.find((n) => n.id === id);
  const name = (id: string) => `${node(id)?.name ?? "?"} (${layerName(node(id)?.layer ?? "")})`;
  const options = Object.fromEntries(graph.nodes.map((n) => [n.id, `${layerName(n.layer)} · ${n.name}`]));
  const bothModules = isModuleNode(link.from) && isModuleNode(link.to);
  const ready = !!link.from && !!link.to && link.from !== link.to && !bothModules;
  const journeys = [...new Set(graph.links.flatMap((l) => l.journey.split("|")).filter(Boolean))];
  const journey = journeys.includes(picked) ? picked : "";

  const add = async (e: React.FormEvent) => {
    e.preventDefault();
    if (ready && (await save(async () => changeLink(infra, link, true), "Ligação salva."))) setLink({ from: "", to: "", label: "", journey: "" });
  };

  const importLinks = async (text: string, replace: boolean) => {
    const result = applyConnections(text, graph.nodes, graph.links, replace);
    await saveLinks(infra, result.links);
    return `${result.count} ligação(ões) e ${result.journeys} jornada(s) importadas.`;
  };

  const rows = graph.links.map((l) => ({ de: name(l.from), para: name(l.to), rotulo: l.label, jornada: l.journey.replace(/\|/g, ", ") }));

  return (
    <>
      {graph.bottleneck && <Card><p className="text-sm"><strong>Próximo gargalo:</strong> {graph.bottleneck}</p></Card>}
      <div className="flex flex-wrap gap-2">
        {graph.nodes.length < 2 ? (
          <p className="text-sm text-muted-foreground">Cadastre pelo menos duas peças nas camadas para gerar o prompt.</p>
        ) : (
          <AiButton title="Prompt das conexões" allowReplace={graph.links.some((l) => l.ai)} onImport={importLinks}
            prompt={() => connectionsPrompt({ ...ctx, nodes: graph.nodes, links: graph.links })} />
        )}
        <ExportButton title={`${ctx.infraName} · Conexões`} name={`${ctx.infraName}_conexoes`} json={rows}
          body={rows.map((r) => `- ${r.de} → ${r.para}${r.rotulo ? ` · ${r.rotulo}` : ""}${r.jornada ? ` · jornada ${r.jornada}` : ""}`).join("\n")} />
      </div>
      {!!journeys.length && (
        <div className="flex flex-wrap gap-2">
          {journeys.map((j) => (
            <Btn key={j} variant={j === journey ? undefined : "ghost"} onClick={() => { setSelected(""); setPicked(j === journey ? "" : j); }}>
              ▶ {j}
            </Btn>
          ))}
        </div>
      )}
      <LinksMap key={journey} graph={graph} journey={journey} selected={selected}
        onSelect={(id) => { setPicked(""); setSelected(id === selected ? "" : id); }} />
      {selected && node(selected) && (
        <Card className="flex flex-wrap items-center justify-between gap-2 text-sm">
          <span><strong>{node(selected)!.name}</strong> · {layerName(node(selected)!.layer)} · {node(selected)!.status}</span>
          <Btn variant="ghost" onClick={() => setLink({ ...link, from: selected, to: "" })}>Ligar a partir daqui</Btn>
        </Card>
      )}
      <Section title="Nova ligação">
        <form className="grid gap-2 md:grid-cols-2" onSubmit={add}>
          <Select placeholder="De…" options={options} value={link.from} onChange={(e) => setLink({ ...link, from: e.target.value })} />
          <Select placeholder="Para…" options={options} value={link.to} onChange={(e) => setLink({ ...link, to: e.target.value })} />
          <input className={inputClass} maxLength={40} placeholder="O que passa (ex.: leads)" aria-label="O que passa" value={link.label} onChange={(e) => setLink({ ...link, label: e.target.value })} />
          <input className={inputClass} maxLength={60} placeholder="Jornada (opcional)" aria-label="Jornada" list="jornadas" value={link.journey} onChange={(e) => setLink({ ...link, journey: e.target.value })} />
          <datalist id="jornadas">{journeys.map((j) => <option key={j} value={j} />)}</datalist>
          <Btn type="submit" loading={busy} disabled={!ready}>Ligar</Btn>
        </form>
        {bothModules && <p className="text-xs text-muted-foreground">Módulos se ligam sozinhos pelo que entregam e pelo que precisam.</p>}
      </Section>
      <Section title={`Ligações (${graph.links.length})`}>
        {!graph.links.length && <p className="text-sm text-muted-foreground">Nenhuma ligação.</p>}
        <ul className="space-y-2">
          {graph.links.map((l) => (
            <li key={`${l.from}>${l.to}`} className="flex items-center justify-between gap-2 border-b border-border pb-2 text-sm">
              <span>
                {name(l.from)} → {name(l.to)}
                {l.label && <span className="text-muted-foreground"> · {l.label}</span>}
                {l.journey && <span className="text-muted-foreground"> · jornada {l.journey.replace(/\|/g, ", ")}</span>}
              </span>
              {l.auto ? (
                <span className="text-xs text-muted-foreground">automática</span>
              ) : (
                <Btn variant="ghost" disabled={busy} onClick={() => {
                  if (window.confirm("Remover esta ligação?")) void save(async () => changeLink(infra, l, false), "Ligação removida.");
                }}>Remover</Btn>
              )}
            </li>
          ))}
        </ul>
      </Section>
      <p className="text-xs text-muted-foreground">Camadas: {LAYERS.map((l) => l.name).join(" → ")}. ▣ marca um módulo.</p>
    </>
  );
}
