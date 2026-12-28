"use client";

// Ato 1: os traços de personalidade e o tom de voz.
import type { Obj } from "@/lib/gestao/mapping";
import { Card } from "@/components/imobgrowth/app/ui";
import { Act, EditButton, Kicker } from "../market/parts";
import { Reveal } from "../personas/parts";
import { sentences, traits, type Edit } from "./model";
import { Blank } from "./parts";

export function Soul({ brand, onEdit }: { brand: Obj; onEdit: Edit }) {
  const cards = traits(brand.personality);
  const tone = sentences(brand.voice_tone);
  return (
    <Act id="alma" step={1} title="Alma" question="Quem é a marca?"
      action={<EditButton label="Editar personalidade e tom" onClick={() => onEdit(["personality", "voice_tone"])} />}>
      {cards.length ? (
        <div className="grid gap-3 md:grid-cols-3">
          {cards.map((t, i) => (
            <Reveal key={i} i={i}>
              <Card className="relative h-full overflow-hidden border-primary/30 bg-gradient-to-br from-primary/15 to-card p-5">
                <span aria-hidden className="absolute -right-2 -top-6 text-8xl font-black text-primary/10">{i + 1}</span>
                <p className="relative text-lg font-black leading-snug tracking-tight">{t.title}</p>
                {t.text && <p className="relative mt-2 text-sm text-muted-foreground">{t.text}</p>}
              </Card>
            </Reveal>
          ))}
        </div>
      ) : <Blank field="personality" onEdit={onEdit} />}

      {tone.length ? (
        <Card className="p-5 md:p-6">
          <Kicker>Tom de voz</Kicker>
          <ul className="mt-3 space-y-3">
            {tone.map((line, i) => (
              <li key={i} className="border-l-4 border-primary/60 pl-4 text-base font-semibold leading-snug md:text-lg">{line}</li>
            ))}
          </ul>
        </Card>
      ) : <Blank field="voice_tone" onEdit={onEdit} />}
    </Act>
  );
}
