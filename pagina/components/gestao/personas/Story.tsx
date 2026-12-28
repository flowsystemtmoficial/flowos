"use client";

// Atos 1 a 3: a pessoa, o que passa na cabeça dela e a virada que ela quer.
import { ArrowRight, Copy, Trophy } from "lucide-react";
import { toast } from "sonner";
import { str, type Obj } from "@/lib/gestao/mapping";
import { Card, copy } from "@/components/imobgrowth/app/ui";
import { Act, EditButton, Kicker } from "../market/parts";
import { identity, lines, transformation, type Edit } from "./model";
import { Blank, Reveal } from "./parts";

export function Person({ persona, onEdit }: { persona: Obj; onEdit: Edit }) {
  const traits = lines(persona.characteristics), mindset = str(persona.mindset_pains);
  return (
    <Act id="pessoa" step={1} title="A pessoa" question="Como é o dia a dia de quem vai comprar?"
      action={<EditButton label="Editar pessoa" onClick={() => onEdit(["characteristics", "mindset_pains"])} />}>
      {traits.length ? (
        <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          {traits.map((t, i) => (
            <Reveal key={i} i={i}>
              <Card className="h-full">
                <span aria-hidden className="text-2xl font-black tabular-nums text-primary/40">{String(i + 1).padStart(2, "0")}</span>
                <p className="mt-1 text-sm">{t}</p>
              </Card>
            </Reveal>
          ))}
        </div>
      ) : <Blank field="characteristics" onEdit={onEdit} />}
      {mindset ? (
        <Reveal>
          <Card className="relative overflow-hidden p-6 md:p-10">
            <span aria-hidden className="pointer-events-none absolute -top-6 left-3 font-serif text-[10rem] leading-none text-primary/15">“</span>
            <Kicker className="relative">Monólogo interno</Kicker>
            <p className="relative mt-3 max-w-4xl whitespace-pre-wrap text-lg leading-relaxed md:text-xl">{mindset}</p>
          </Card>
        </Reveal>
      ) : <Blank field="mindset_pains" onEdit={onEdit} />}
    </Act>
  );
}

export function Mind({ persona, onEdit }: { persona: Obj; onEdit: Edit }) {
  const quotes = lines(persona.language_quotes);
  const who = identity(persona);
  return (
    <Act id="mente" step={2} title="Na cabeça dele" question="Com que palavras isso é dito? Toque numa frase para copiar."
      action={<EditButton label="Editar falas" onClick={() => onEdit(["language_quotes"])} />}>
      {quotes.length ? (
        <div className="mx-auto max-w-3xl overflow-hidden rounded-3xl border border-border bg-card">
          <div className="flex items-center gap-3 border-b border-border bg-muted/50 px-4 py-3">
            <span className="grid size-9 place-items-center rounded-full bg-primary text-xs font-black text-primary-foreground">{who.initials}</span>
            <div>
              <p className="text-sm font-bold">{who.name}</p>
              <p className="text-xs text-emerald-500">do jeito que se fala</p>
            </div>
          </div>
          <div className="space-y-2 p-4">
            {quotes.map((q, i) => (
              <Reveal key={i} i={i}>
                <button type="button" onClick={() => void copy(q, (m) => toast.success(m))}
                  className="group flex max-w-[90%] cursor-pointer items-end gap-2 rounded-2xl rounded-tl-sm bg-muted px-4 py-2.5 text-left text-sm transition hover:bg-primary/15">
                  <span>{q}</span>
                  <Copy aria-hidden className="size-3.5 shrink-0 text-muted-foreground opacity-40 group-hover:opacity-100" />
                </button>
              </Reveal>
            ))}
          </div>
        </div>
      ) : <Blank field="language_quotes" onEdit={onEdit} />}
    </Act>
  );
}

export function Turn({ persona, onEdit }: { persona: Obj; onEdit: Edit }) {
  const { whole, before, after } = transformation(persona.transformation);
  const desires = lines(persona.desires), ambition = str(persona.aspirations);
  return (
    <Act id="virada" step={3} title="A virada" question="De onde a pessoa sai e aonde quer chegar?"
      action={<EditButton label="Editar virada" onClick={() => onEdit(["transformation", "desires", "aspirations"])} />}>
      {after ? (
        <div className="grid items-stretch gap-3 md:grid-cols-[1fr_auto_1fr]">
          <Reveal>
            <Card className="h-full border-red-500/40 bg-red-500/5 p-5">
              <Kicker className="text-red-500">Antes</Kicker>
              <p className="mt-2 whitespace-pre-wrap text-sm leading-relaxed">{before}</p>
            </Card>
          </Reveal>
          <ArrowRight aria-hidden className="size-8 rotate-90 self-center justify-self-center text-primary md:rotate-0" />
          <Reveal i={3}>
            <Card className="h-full border-emerald-500/40 bg-emerald-500/5 p-5">
              <Kicker className="text-emerald-500">Depois</Kicker>
              <p className="mt-2 whitespace-pre-wrap text-sm leading-relaxed">{after}</p>
            </Card>
          </Reveal>
        </div>
      ) : whole ? (
        <Card className="whitespace-pre-wrap p-5 text-sm leading-relaxed">{whole}</Card>
      ) : <Blank field="transformation" onEdit={onEdit} />}

      {/* A escada: a ambição no topo, os desejos práticos sustentando. */}
      <div className="space-y-3">
        {ambition ? (
          <Reveal className="mx-auto max-w-2xl">
            <Card className="border-primary/50 bg-gradient-to-b from-primary/20 to-card p-5 text-center">
              <Trophy aria-hidden className="mx-auto size-7 text-primary" />
              <Kicker className="mt-2 text-primary">A ambição maior</Kicker>
              <p className="mt-1 text-lg font-black leading-snug">{ambition}</p>
            </Card>
          </Reveal>
        ) : <Blank field="aspirations" onEdit={onEdit} />}
        {desires.length ? (
          <div className="grid gap-3 md:grid-cols-3">
            {desires.map((d, i) => (
              <Reveal key={i} i={i}>
                <Card className="h-full border-t-4 border-t-primary/60">
                  <Kicker>Desejo {i + 1}</Kicker>
                  <p className="mt-1 text-sm">{d}</p>
                </Card>
              </Reveal>
            ))}
          </div>
        ) : <Blank field="desires" onEdit={onEdit} />}
      </div>
    </Act>
  );
}
