"use client";

// Ato 2: o dicionário da marca e o detector de voz (roda só no navegador, nada é salvo).
import { Ban, CircleCheck, MessageCircle, OctagonAlert, ScanSearch, TriangleAlert } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import type { Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Card, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { Act, EditButton, Kicker } from "../market/parts";
import { lines } from "../personas/model";
import { inspect, LONG_SENTENCE, type Edit } from "./model";
import { Blank } from "./parts";

export function Voice({ brand, onEdit }: { brand: Obj; onEdit: Edit }) {
  const keywords = lines(brand.keywords);
  const terms = lines(brand.service_terms);
  const avoid = lines(brand.avoid_terms);
  return (
    <Act id="voz" step={2} title="Voz" question="Como ela fala e o que nunca diz?"
      action={<EditButton label="Editar dicionário" onClick={() => onEdit(["keywords", "service_terms", "avoid_terms"])} />}>
      <div className="grid gap-3 lg:grid-cols-2">
        <Card className="space-y-4 border-emerald-500/40 bg-emerald-500/5 p-5">
          <p className="flex items-center gap-2 text-lg font-black text-emerald-500"><MessageCircle className="size-5" /> Diga</p>
          <Words title="Fala com o cliente" field="keywords" words={keywords} onEdit={onEdit} />
          <Words title="Descreve o serviço" field="service_terms" words={terms} onEdit={onEdit} />
        </Card>
        <Card className="space-y-4 border-red-500/40 bg-red-500/5 p-5">
          <p className="flex items-center gap-2 text-lg font-black text-red-500"><Ban className="size-5" /> Nunca diga</p>
          {avoid.length ? (
            <ul className="space-y-2">
              {avoid.map((word, i) => (
                <li key={i} className="text-base font-semibold text-muted-foreground line-through decoration-red-500 decoration-2">{word}</li>
              ))}
            </ul>
          ) : <Blank field="avoid_terms" onEdit={onEdit} />}
        </Card>
      </div>
      <Detector avoid={avoid} house={[...keywords, ...terms]} />
    </Act>
  );
}

function Words({ title, field, words, onEdit }: { title: string; field: string; words: string[]; onEdit: Edit }) {
  return (
    <div className="space-y-2">
      <Kicker>{title}</Kicker>
      {words.length ? (
        <div className="flex flex-wrap gap-2">
          {words.map((word, i) => (
            <button key={i} type="button" title="Copiar" onClick={() => void copy(word, (m) => toast.success(m))}
              className="cursor-pointer rounded-full border border-emerald-500/40 px-3 py-1.5 text-left text-sm font-semibold hover:bg-emerald-500/15">
              {word}
            </button>
          ))}
        </div>
      ) : <Blank field={field} onEdit={onEdit} />}
    </div>
  );
}

const VERDICTS = {
  off: { title: "Fora da marca", Icon: OctagonAlert, tone: "border-red-500/50 bg-red-500/10 text-red-500" },
  fix: { title: "Ajuste antes de enviar", Icon: TriangleAlert, tone: "border-amber-500/50 bg-amber-500/10 text-amber-500" },
  ok: { title: "No tom", Icon: CircleCheck, tone: "border-emerald-500/50 bg-emerald-500/10 text-emerald-500" },
};

function Detector({ avoid, house }: { avoid: string[]; house: string[] }) {
  const [text, setText] = useState("");
  const result = inspect(text, avoid, house);
  const verdict = VERDICTS[result.banned.length ? "off" : result.long ? "fix" : "ok"];
  return (
    <Card className="space-y-4 border-primary/40 bg-gradient-to-br from-primary/10 to-card p-5 md:p-6">
      <div>
        <p className="flex items-center gap-2 text-lg font-black"><ScanSearch className="size-5 text-primary" /> Detector de voz</p>
        <p className="text-sm text-muted-foreground">Cole a mensagem, o post ou o pitch antes de enviar.</p>
      </div>
      <textarea aria-label="Texto para conferir" className={inputClass} rows={4} value={text}
        placeholder="Ex.: Boa noite! Seu pedido já está no forno…" onChange={(e) => setText(e.target.value)} />
      {text.trim() && (
        <div className="grid gap-3 lg:grid-cols-[1fr_18rem]">
          <p className="whitespace-pre-wrap break-words rounded-xl border border-border bg-background p-4 text-sm leading-7">
            {result.parts.map((p, i) => (p.kind ? (
              <mark key={i} className={cn("rounded px-1 font-bold", p.kind === "avoid" ? "bg-red-500/20 text-red-500 line-through" : "bg-emerald-500/20 text-emerald-500")}>
                {p.text}
              </mark>
            ) : <span key={i}>{p.text}</span>))}
          </p>
          <div aria-live="polite" className={cn("space-y-2 rounded-xl border p-4", verdict.tone)}>
            <verdict.Icon aria-hidden className="size-8" />
            <p className="text-xl font-black leading-tight">{verdict.title}</p>
            <ul className="space-y-1 text-xs text-foreground">
              <li>{result.banned.length ? `Tire: ${result.banned.join(", ")}` : "Nenhuma palavra proibida."}</li>
              <li>{result.ours.length ? `Da casa: ${result.ours.join(", ")}` : "Nenhuma expressão da casa."}</li>
              {!!result.long && <li>{result.long === 1 ? "1 frase longa" : `${result.long} frases longas`} (mais de {LONG_SENTENCE} palavras).</li>}
            </ul>
          </div>
        </div>
      )}
      <p className="text-[11px] text-muted-foreground">Acha a expressão como foi cadastrada, sem sinônimos. Nada é salvo.</p>
    </Card>
  );
}
