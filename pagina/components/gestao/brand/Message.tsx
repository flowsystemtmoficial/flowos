"use client";

// Atos 3 e 4: o que a marca promete e o que ela nunca quebra.
import { ShieldCheck } from "lucide-react";
import { str, type Obj } from "@/lib/gestao/mapping";
import { Card } from "@/components/imobgrowth/app/ui";
import { Act, EditButton, Kicker } from "../market/parts";
import { lines } from "../personas/model";
import { Reveal } from "../personas/parts";
import type { Edit } from "./model";
import { Blank, CopyButton } from "./parts";

export function Message({ brand, onEdit }: { brand: Obj; onEdit: Edit }) {
  const master = str(brand.master_message);
  const pitch = str(brand.commercial_message);
  return (
    <Act id="mensagem" step={3} title="Mensagem" question="O que ela promete?"
      action={<EditButton label="Editar mensagens" onClick={() => onEdit(["master_message", "commercial_message"])} />}>
      <div className="grid gap-3 lg:grid-cols-2">
        {master ? (
          <Card className="flex flex-col justify-between gap-4 border-primary/40 bg-gradient-to-br from-primary/20 to-card p-6">
            <div className="flex items-center justify-between">
              <Kicker className="text-primary">Mensagem-mestra</Kicker>
              <CopyButton text={master} label="Copiar mensagem-mestra" />
            </div>
            <p className="text-2xl font-black leading-tight tracking-tight">{master}</p>
            <p className="text-xs text-muted-foreground">A frase que todo canal repete.</p>
          </Card>
        ) : <Blank field="master_message" onEdit={onEdit} />}

        {pitch ? (
          <Card className="space-y-3 p-5">
            <div className="flex items-center justify-between">
              <Kicker>Mensagem comercial · como chega no WhatsApp</Kicker>
              <CopyButton text={pitch} label="Copiar mensagem comercial" />
            </div>
            <div className="rounded-xl bg-muted/50 p-4">
              <div className="ml-auto max-w-[90%] space-y-2 rounded-2xl rounded-tr-sm bg-emerald-900 p-3 text-sm text-emerald-50">
                {lines(pitch).map((line, i) => <p key={i}>{line}</p>)}
                <p aria-hidden className="text-right text-[10px] text-emerald-200/70">✓✓</p>
              </div>
            </div>
          </Card>
        ) : <Blank field="commercial_message" onEdit={onEdit} />}
      </div>
    </Act>
  );
}

export function Conduct({ brand, onEdit }: { brand: Obj; onEdit: Edit }) {
  const rules = lines(brand.notes);
  return (
    <Act id="codigo" step={4} title="Código de conduta" question="O que nunca se quebra?"
      action={<EditButton label="Editar regras" onClick={() => onEdit(["notes"])} />}>
      {rules.length ? (
        <ol className="grid gap-3 md:grid-cols-2">
          {rules.map((rule, i) => (
            <li key={i}>
              <Reveal i={i} className="h-full">
                <Card className="flex h-full items-start gap-3">
                  <span className="text-2xl font-black tabular-nums text-primary">{String(i + 1).padStart(2, "0")}</span>
                  <p className="min-w-0 flex-1 text-sm leading-relaxed">{rule}</p>
                  <ShieldCheck aria-hidden className="size-4 shrink-0 text-muted-foreground" />
                </Card>
              </Reveal>
            </li>
          ))}
        </ol>
      ) : <Blank field="notes" onEdit={onEdit} />}
    </Act>
  );
}
