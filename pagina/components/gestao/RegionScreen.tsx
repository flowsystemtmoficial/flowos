"use client";

// Base de Operações: de onde o dono atende (`alinhamento:getRegiao` / `saveRegiao`), o alcance e as cidades a conquistar.
// A região entra no começo dos prompts de IA.
import { useQuery } from "@tanstack/react-query";
import { Copy, Radar } from "lucide-react";
import { MotionConfig } from "motion/react";
import { useState, type FormEvent } from "react";
import { toast } from "sonner";
import { Btn, Card, Empty, Field, Modal, Page, QueryState, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";
import { regionBlock, useRegion, type Cidade, type Regiao } from "@/lib/gestao/regiao";
import type { Obj } from "@/lib/gestao/mapping";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { AiButton } from "./AiTools";
import { useSweep } from "./leads/useSweep";
import { Act, ActNav } from "./market/parts";
import { Command, NextMove } from "./region/Command";
import { buildCities, cityKey, citiesPrompt, mergeCities, nextMove, parseCities, parseHours, searchName, type City } from "./region/model";
import { ReachMap } from "./region/ReachMap";
import { Waves } from "./region/Waves";

const ACTS = [["alcance", "Alcance"], ["ondas", "Ondas"], ["briefing", "Briefing da IA"]] as const;

export function RegionScreen() {
  const q = useRegion();
  return (
    <Page>
      <QueryState q={q} />
      {q.data && <Room region={q.data} />}
    </Page>
  );
}

const persist = (region: Regiao) => mutate("alinhamento:saveRegiao", region);

function Room({ region }: { region: Regiao }) {
  const leads = useQuery({ queryKey: ["gt_leads", "crm"], queryFn: () => query<Obj[]>("gt_leads:list", { productId: P.leadsProduct }) });
  const sweep = useSweep();
  const { busy, run } = useAction();
  const [draft, setDraft] = useState<number | null>(null);
  const [modal, setModal] = useState<"base" | "cidade" | null>(null);
  const [target, setTarget] = useState("");

  const savedReach = Number(region.horasDeslocamento) || 0;
  const reach = draft ?? savedReach;
  const cities = buildCities(region, reach, leads.data ?? []);
  const sweeping = sweep.sweeping ? target : "";

  // API antiga descarta as cidades: melhor avisar do que perder o que foi digitado.
  const canAddCities = region.cidades !== undefined;
  const addCity = () => (canAddCities ? setModal("cidade") : void toast.error("Publique a API para guardar cidades."));

  const commitReach = () => {
    if (draft === null || busy) return;
    if (draft === savedReach) return setDraft(null);
    void run(() => persist({ ...region, horasDeslocamento: draft }), "Alcance salvo.").then(() => setDraft(null));
  };

  const sweepCity = (city: City) => {
    const name = searchName(city.nome, region.estado);
    if (!sweep.ready || sweep.sweeping) return;
    if (!window.confirm(`Varrer ${name}? Usa a busca paga do Google Maps (${sweep.segments.join(", ")}).`)) return;
    setTarget(city.nome);
    sweep.sweepCity(name);
  };

  const removeCity = (city: City) => {
    if (!window.confirm(`Tirar ${city.nome} do território? Os leads continuam no CRM.`)) return;
    void run(() => persist({ ...region, cidades: (region.cidades ?? []).filter((c) => cityKey(c.nome) !== cityKey(city.nome)) }), "Cidade removida.");
  };

  return (
    <MotionConfig reducedMotion="user">
      <Command region={region} reach={reach} cities={cities} onEdit={() => setModal("base")} onAddCity={addCity}
        actions={
          <>
            <Btn variant="ghost" onClick={() => setModal("base")}>Editar base</Btn>
            {canAddCities && (
              <AiButton title="Cidades vizinhas" label="Descobrir cidades com IA" prompt={() => citiesPrompt(region, reach)}
                onImport={async (text) => {
                  const found = parseCities(text);
                  await persist({ ...region, cidades: mergeCities(region.cidades ?? [], found) });
                  return `${found.length} cidades importadas.`;
                }} />
            )}
            {cities[0]?.base && (
              <Btn loading={sweeping === cities[0].nome} disabled={!sweep.ready || sweep.sweeping} onClick={() => sweepCity(cities[0])}>
                <Radar className="size-4" /> Varrer
              </Btn>
            )}
          </>
        } />
      {leads.error && <Empty>Não deu para ler os leads: {leads.error.message}</Empty>}
      {leads.data && <NextMove move={nextMove(cities)} busy={sweep.sweeping} onSweep={sweepCity} onEdit={() => setModal("base")} onAddCity={addCity} />}
      <ActNav acts={ACTS} label="Atos da região" />
      <ReachMap cities={cities} reach={reach} savedReach={savedReach} onDrag={setDraft} onCommit={commitReach} />
      <Waves cities={cities} sweeping={sweeping} ready={sweep.ready} onSweep={sweepCity} onRemove={removeCity} onAddCity={addCity} />
      <Briefing text={regionBlock(region).trim()} />
      {modal === "base" && <BaseModal region={region} onClose={() => setModal(null)} />}
      {modal === "cidade" && <CityModal region={region} onClose={() => setModal(null)} />}
    </MotionConfig>
  );
}

function Briefing({ text }: { text: string }) {
  return (
    <Act id="briefing" step={3} title="Briefing da IA" question="O que toda IA lê sobre o seu território antes de responder?"
      action={text && (
        <Btn variant="ghost" onClick={() => void copy(text, (m) => toast.success(m))}><Copy className="size-4" /> Copiar</Btn>
      )}>
      {text ? (
        <Card className="border-primary/30 p-5">
          <pre className="whitespace-pre-wrap font-mono text-xs leading-relaxed">{text}</pre>
        </Card>
      ) : (
        <Empty>Preencha a base para a IA saber de onde você parte.</Empty>
      )}
    </Act>
  );
}

function BaseModal({ region, onClose }: { region: Regiao; onClose: () => void }) {
  const [cidade, setCidade] = useState(region.cidade ?? "");
  const [estado, setEstado] = useState(region.estado ?? "");
  const [horas, setHoras] = useState(region.horasDeslocamento ? String(region.horasDeslocamento).replace(".", ",") : "");
  const [observacoes, setObservacoes] = useState(region.observacoes ?? "");
  const { busy, run } = useAction();

  const submit = (e: FormEvent) => {
    e.preventDefault();
    const next = { ...region, cidade: cidade.trim(), estado: estado.trim(), horasDeslocamento: parseHours(horas), observacoes: observacoes.trim() };
    void run(async () => (await persist(next), true), "Base salva.").then((ok) => ok && onClose());
  };

  return (
    <Modal open onClose={onClose} title="Sua base">
      <form className="space-y-3" onSubmit={submit}>
        <Field label="Cidade">
          <input className={inputClass} maxLength={120} value={cidade} onChange={(e) => setCidade(e.target.value)} />
        </Field>
        <Field label="Estado">
          <input className={inputClass} maxLength={60} value={estado} onChange={(e) => setEstado(e.target.value)} />
        </Field>
        <Field label="Atende presencialmente até quantas horas de distância?">
          <input className={inputClass} inputMode="decimal" value={horas} onChange={(e) => setHoras(e.target.value)} />
        </Field>
        <Field label="Plano de ataque (onde quer começar, por quê…)">
          <textarea className={inputClass} rows={4} maxLength={1000} value={observacoes} onChange={(e) => setObservacoes(e.target.value)} />
        </Field>
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}

function CityModal({ region, onClose }: { region: Regiao; onClose: () => void }) {
  const [nome, setNome] = useState("");
  const [horas, setHoras] = useState("");
  const { busy, run } = useAction();

  const submit = (e: FormEvent) => {
    e.preventDefault();
    const city: Cidade = { nome: nome.trim(), horas: parseHours(horas) };
    if (!city.nome || !city.horas) return void toast.error("Informe a cidade e o tempo de viagem.");
    void run(async () => (await persist({ ...region, cidades: mergeCities(region.cidades ?? [], [city]) }), true), "Cidade adicionada.")
      .then((ok) => ok && onClose());
  };

  return (
    <Modal open onClose={onClose} title="Nova cidade no território">
      <form className="space-y-3" onSubmit={submit}>
        <Field label="Cidade">
          <input className={inputClass} maxLength={120} value={nome} onChange={(e) => setNome(e.target.value)} />
        </Field>
        <Field label="Quantas horas de viagem?">
          <input className={inputClass} inputMode="decimal" placeholder="0,8" value={horas} onChange={(e) => setHoras(e.target.value)} />
        </Field>
        <Btn type="submit" loading={busy}>Adicionar</Btn>
      </form>
    </Modal>
  );
}
