"use client";

// Personas (Sala do Cliente): escolhe a persona, salva e monta os cinco atos.
import { ChevronDown, UserRound } from "lucide-react";
import { MotionConfig } from "motion/react";
import Link from "next/link";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useWorkspace } from "@/lib/gestao/business";
import { useAln } from "@/lib/gestao/queries";
import { allNiches, monthlyLoss, nichePersonas, str, type Obj } from "@/lib/gestao/mapping";
import { importPersona, personaPrompt } from "@/lib/gestao/prompts/mapping";
import { cn } from "@/lib/utils";
import { Btn, Card, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { AiButton } from "../AiTools";
import { FieldsModal, useSave } from "../mapping-parts";
import { ActNav } from "../market/parts";
import { Approach } from "./Approach";
import { Arena } from "./Arena";
import { Hero } from "./Hero";
import { fieldsOf, identity, PERSONA } from "./model";
import { NicheSelect, savePersona } from "./shared";
import { Mind, Person, Turn } from "./Story";

const ACTS = [["pessoa", "Pessoa"], ["mente", "Mente"], ["virada", "Virada"], ["abordagem", "Abordagem"], ["arena", "Arena"]] as const;

export function PersonaScreen({ nicheId }: { nicheId: string }) {
  const ws = useWorkspace();
  const q = useAln<{ personas?: Obj[] }>("listBusiness");
  const { busy, save } = useSave();
  const [editing, setEditing] = useState<{ value: Obj; keys?: string[] } | null>(null);
  const [selected, setSelected] = useState("");
  const market = ws.data?.market;
  const infraId = ws.data?.infra?.id;
  const niches = allNiches(market ?? null);
  const niche = niches.find((n) => n.id === decodeURIComponent(nicheId));
  const personas = niche ? nichePersonas(q.data?.personas, infraId, niche) : [];
  const ready = !!ws.data && !!q.data;
  const canEdit = !!infraId && !!niche;
  const current = personas.find((p) => str(p.id) === selected) ?? personas[0];

  // Persona nova nasce neste nicho.
  const persist = (v: Obj) => savePersona(v, infraId, str(v.niche_id) || (v.id ? "" : str(niche?.id)));
  const link = (p: Obj, id: string) =>
    void save(() => persist({ ...p, niche_id: id }), `Persona vinculada a ${str(niches.find((n) => n.id === id)?.name)}.`);
  const remove = (p: Obj) => {
    if (window.confirm(`Excluir a persona "${str(p.name)}"?`)) {
      void save(() => mutate("alinhamento:removeBusiness", { entity: "persona", id: p.id }), "Persona excluída.");
    }
  };

  return (
    <Page title="Personas" subtitle={niche ? `Quem compra · ${str(niche.name)}` : "Quem compra"} actions={canEdit ? (
      <div className="flex flex-wrap gap-2">
        <AiButton title="Prompt da persona" allowReplace hint="Com persona cadastrada, a resposta atualiza a que está aberta."
          prompt={() => personaPrompt(PERSONA.map(([k, l]) => [k, l]), market, niche?.id)}
          onImport={async (text, replace) => {
            await persist(importPersona(PERSONA.map(([k]) => k), current ?? {}, text, replace));
            return "Persona importada.";
          }} />
        <Btn onClick={() => setEditing({ value: {} })}>Nova persona</Btn>
      </div>
    ) : undefined}>
      <QueryState q={ws} />
      <QueryState q={q} />
      <Link href="/gestao/personas" className="text-sm text-muted-foreground hover:text-foreground">‹ Todos os nichos</Link>
      {ready && !niche && <p className="text-sm text-muted-foreground">Nicho não encontrado.</p>}
      {ready && niche && !current && (
        <Card className="space-y-3 border-dashed border-primary/40 bg-gradient-to-br from-primary/10 to-card p-10 text-center">
          <UserRound aria-hidden className="mx-auto size-12 text-primary" />
          <p className="text-2xl font-black tracking-tight">Para quem você vende?</p>
          <p className="mx-auto max-w-md text-sm text-muted-foreground">
            O nicho {str(niche.name)} ainda não tem persona. Gere uma pelo Prompt IA ou preencha em Nova persona.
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
          <div className="flex flex-wrap items-center gap-2">
            <span className="text-sm text-muted-foreground">Nicho desta persona</span>
            <NicheSelect persona={current} niches={niches} disabled={busy} onLink={(id) => link(current, id)} />
          </div>
          <Hero key={`hero-${str(current.id)}`} persona={current} monthly={monthlyLoss(niche)} niche={str(niche?.name)} busy={busy}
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
    </Page>
  );
}
