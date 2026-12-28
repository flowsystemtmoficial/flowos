"use client";

// Personas (Sala do Cliente): escolhe a persona, salva e monta os cinco atos.
import { ChevronDown, UserRound } from "lucide-react";
import { MotionConfig } from "motion/react";
import { useState, type ReactNode } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useWorkspace, type Market } from "@/lib/gestao/business";
import { useAln } from "@/lib/gestao/queries";
import { allNiches, focusNiche, monthlyLoss, nichePersonas, str, type Obj } from "@/lib/gestao/mapping";
import { importPersona, personaPrompt } from "@/lib/gestao/prompts/mapping";
import { cn } from "@/lib/utils";
import { Btn, Card, inputClass, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { AiButton } from "../AiTools";
import { FieldsModal, useSave } from "../mapping-parts";
import { ActNav } from "../market/parts";
import { Approach } from "./Approach";
import { Arena } from "./Arena";
import { Hero } from "./Hero";
import { fieldsOf, identity, PERSONA } from "./model";
import { Mind, Person, Turn } from "./Story";

const ACTS = [["pessoa", "Pessoa"], ["mente", "Mente"], ["virada", "Virada"], ["abordagem", "Abordagem"], ["arena", "Arena"]] as const;

/** Personas da infraestrutura: registros do Business. */
export function PersonasScreen() {
  const ws = useWorkspace();
  const q = useAln<{ personas?: Obj[] }>("listBusiness");
  const infraId = ws.data?.infra?.id;
  return (
    <PersonaRoom market={ws.data?.market} infraId={infraId} all={q.data?.personas} canEdit={!!infraId} ready={!!ws.data && !!q.data}
      persist={(v) => mutate("alinhamento:saveBusiness", { entity: "persona", ...v, infrastructure_id: infraId })}
      destroy={(id) => mutate("alinhamento:removeBusiness", { entity: "persona", id })}
      shell={(subtitle, actions, body) => (
        <Page title="Personas" subtitle={subtitle} actions={actions}>
          <QueryState q={ws} />
          <QueryState q={q} />
          {body}
        </Page>
      )} />
  );
}

/** A sala em si, sem saber de onde as personas vêm. */
export function PersonaRoom({ market, infraId, all, canEdit, ready, persist: write, destroy, shell }: {
  market: Market | null | undefined; infraId?: string; all: Obj[] | undefined; canEdit: boolean; ready: boolean;
  persist: (persona: Obj) => Promise<unknown>; destroy: (id: unknown) => Promise<unknown>;
  shell: (subtitle: string, actions: ReactNode, body: ReactNode) => ReactNode;
}) {
  const { busy, save } = useSave();
  const [editing, setEditing] = useState<{ value: Obj; keys?: string[] } | null>(null);
  const [selected, setSelected] = useState("");
  const niches = allNiches(market ?? null);
  const focus = focusNiche(market ?? null);
  const personas = nichePersonas(all, infraId, focus);
  // Sem vínculo, ou presas a um nicho que foi excluído.
  const unlinked = niches.length
    ? nichePersonas(all, infraId, undefined).filter((p) => !niches.some((n) => n.id === str(p.niche_id)))
    : [];
  const current = personas.find((p) => str(p.id) === selected) ?? personas[0];

  const persist = (v: Obj) => write({
    ...(v.id ? { id: v.id } : {}), status: str(v.status) || "ativa",
    ...Object.fromEntries(PERSONA.map(([k]) => [k, str(v[k])])),
    // Persona nova nasce no nicho em foco.
    niche_id: str(v.niche_id) || (v.id ? "" : str(focus?.id)),
  });
  const link = (p: Obj, nicheId: string) =>
    void save(() => persist({ ...p, niche_id: nicheId }), `Persona vinculada a ${str(niches.find((n) => n.id === nicheId)?.name)}.`);
  const nicheSelect = (p: Obj) => {
    const value = niches.some((n) => n.id === str(p.niche_id)) ? str(p.niche_id) : "";
    return (
      <div className="w-full max-w-xs">
        <select aria-label={`Nicho de ${identity(p).name}`} className={inputClass} value={value} disabled={busy}
          onChange={(e) => link(p, e.target.value)}>
          <option value="" disabled>Vincular a um nicho…</option>
          {niches.filter((n) => n.status !== "arquivado" || n.id === value).map((n) => (
            <option key={n.id} value={n.id}>{str(n.name)}</option>
          ))}
        </select>
      </div>
    );
  };
  const remove = (p: Obj) => {
    if (window.confirm(`Excluir a persona "${str(p.name)}"?`)) {
      void save(() => destroy(p.id), "Persona excluída.");
    }
  };

  return shell(
    focus ? `Quem compra · ${str(focus.name)}` : "Quem compra",
    canEdit ? (
      <div className="flex flex-wrap gap-2">
        <AiButton title="Prompt da persona" allowReplace hint="Com persona cadastrada, a resposta atualiza a que está aberta."
          prompt={() => personaPrompt(PERSONA.map(([k, l]) => [k, l]), market)}
          onImport={async (text, replace) => {
            await persist(importPersona(PERSONA.map(([k]) => k), current ?? {}, text, replace));
            return "Persona importada.";
          }} />
        <Btn onClick={() => setEditing({ value: {} })}>Nova persona</Btn>
      </div>
    ) : undefined,
    <>
      {unlinked.length > 0 && (
        <Card className="space-y-3 border-dashed border-primary/40 p-4">
          <p className="text-sm font-bold">Sem nicho</p>
          {unlinked.map((p) => (
            <div key={str(p.id)} className="flex flex-wrap items-center justify-between gap-2">
              <span className="text-sm">{identity(p).name}</span>
              {nicheSelect(p)}
            </div>
          ))}
        </Card>
      )}
      {ready && !current && (
        <Card className="space-y-3 border-dashed border-primary/40 bg-gradient-to-br from-primary/10 to-card p-10 text-center">
          <UserRound aria-hidden className="mx-auto size-12 text-primary" />
          <p className="text-2xl font-black tracking-tight">Para quem você vende?</p>
          <p className="mx-auto max-w-md text-sm text-muted-foreground">
            {focus ? `O nicho ${str(focus.name)} ainda não tem persona.` : "Persona ainda não definida."} Gere uma pelo Prompt IA ou preencha em Nova persona.
          </p>
        </Card>
      )}

      {current && (
        <MotionConfig reducedMotion="user">
          {personas.length > 1 && (
            <div role="group" aria-label="Personas" className="flex gap-2 overflow-x-auto pb-1">
              {personas.map((p) => (
                <button key={str(p.id)} type="button" aria-pressed={p === current} onClick={() => setSelected(str(p.id))}
                  className={cn("shrink-0 cursor-pointer rounded-full border px-4 py-1.5 text-sm font-bold",
                    p === current ? "border-primary bg-primary text-primary-foreground" : "border-border text-muted-foreground hover:bg-muted")}>
                  {identity(p).name}
                </button>
              ))}
            </div>
          )}
          {niches.length > 0 && !unlinked.includes(current) && (
            <div className="flex flex-wrap items-center gap-2">
              <span className="text-sm text-muted-foreground">Nicho desta persona</span>
              {nicheSelect(current)}
            </div>
          )}
          <Hero key={`hero-${str(current.id)}`} persona={current} monthly={monthlyLoss(focus)} niche={str(focus?.name)} busy={busy}
            onEdit={(keys) => setEditing({ value: current, keys })} onRemove={() => remove(current)} />
          <ActNav acts={ACTS} label="Atos da persona" />
          <Person persona={current} onEdit={(keys) => setEditing({ value: current, keys })} />
          <Mind persona={current} onEdit={(keys) => setEditing({ value: current, keys })} />
          <Turn persona={current} onEdit={(keys) => setEditing({ value: current, keys })} />
          <Approach key={`approach-${str(current.id)}`} persona={current} onEdit={(keys) => setEditing({ value: current, keys })} />
          <Arena key={`arena-${str(current.id)}`} persona={current} onEdit={(keys) => setEditing({ value: current, keys })} />
          {str(current.notes) && (
            <details className="group rounded-2xl border border-border bg-card p-4">
              <summary className="flex cursor-pointer list-none items-center justify-between text-sm font-bold">
                De onde vêm os números
                <ChevronDown aria-hidden className="size-4 transition group-open:rotate-180" />
              </summary>
              <p className="mt-3 whitespace-pre-wrap break-words text-sm text-muted-foreground">{str(current.notes)}</p>
            </details>
          )}
        </MotionConfig>
      )}

      {editing && (
        <FieldsModal title={editing.value.id ? "Editar persona" : "Nova persona"} fields={fieldsOf(editing.keys)} value={editing.value}
          onSave={(v) => save(() => persist(v))} onClose={() => setEditing(null)} />
      )}
    </>,
  );
}
