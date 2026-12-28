"use client";

// Personas (Sala do Cliente): escolhe a persona, salva e monta os cinco atos.
import { ChevronDown, UserRound } from "lucide-react";
import { MotionConfig } from "motion/react";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useWorkspace } from "@/lib/gestao/business";
import { useAln } from "@/lib/gestao/queries";
import { allNiches, monthlyLoss, str, type Obj } from "@/lib/gestao/mapping";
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
import { Mind, Person, Turn } from "./Story";

const ACTS = [["pessoa", "Pessoa"], ["mente", "Mente"], ["virada", "Virada"], ["abordagem", "Abordagem"], ["arena", "Arena"]] as const;

export function PersonasScreen() {
  const ws = useWorkspace();
  const q = useAln<{ personas?: Obj[] }>("listBusiness");
  const { busy, save } = useSave();
  const [editing, setEditing] = useState<{ value: Obj; keys?: string[] } | null>(null);
  const [selected, setSelected] = useState("");
  const infraId = ws.data?.infra?.id;
  const personas = (q.data?.personas ?? []).filter((p) => str(p.infrastructure_id) === str(infraId) && p.status !== "arquivada");
  const current = personas.find((p) => str(p.id) === selected) ?? personas[0];
  const focus = allNiches(ws.data?.market ?? null).find((n) => n.status === "foco");

  const persist = (v: Obj) => mutate("alinhamento:saveBusiness", {
    entity: "persona", ...(v.id ? { id: v.id } : {}), infrastructure_id: infraId, status: str(v.status) || "ativa",
    ...Object.fromEntries(PERSONA.map(([k]) => [k, str(v[k])])),
  });
  const remove = (p: Obj) => {
    if (window.confirm(`Excluir a persona "${str(p.name)}"?`)) {
      void save(() => mutate("alinhamento:removeBusiness", { entity: "persona", id: p.id }), "Persona excluída.");
    }
  };

  return (
    <Page title="Personas" subtitle="Quem compra" actions={infraId ? (
      <div className="flex flex-wrap gap-2">
        <AiButton title="Prompt da persona" allowReplace hint="Com persona cadastrada, a resposta atualiza a que está aberta."
          prompt={() => personaPrompt(PERSONA.map(([k, l]) => [k, l]), ws.data?.market)}
          onImport={async (text, replace) => {
            await persist(importPersona(PERSONA.map(([k]) => k), current ?? {}, text, replace));
            return "Persona importada.";
          }} />
        <Btn onClick={() => setEditing({ value: {} })}>Nova persona</Btn>
      </div>
    ) : undefined}>
      <QueryState q={ws} />
      <QueryState q={q} />
      {ws.data && q.data && !current && (
        <Card className="space-y-3 border-dashed border-primary/40 bg-gradient-to-br from-primary/10 to-card p-10 text-center">
          <UserRound aria-hidden className="mx-auto size-12 text-primary" />
          <p className="text-2xl font-black tracking-tight">Para quem você vende?</p>
          <p className="mx-auto max-w-md text-sm text-muted-foreground">
            Persona ainda não definida. Gere uma pelo Prompt IA ou preencha em Nova persona.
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
    </Page>
  );
}
