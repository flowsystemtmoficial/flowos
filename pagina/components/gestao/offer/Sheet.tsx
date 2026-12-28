"use client";

// Ato 6 (a folha), o modo pitch e os bastidores.
import { ChevronDown, ChevronLeft, ChevronRight, Copy, Lock, Presentation } from "lucide-react";
import { AnimatePresence, motion } from "motion/react";
import { useState } from "react";
import { toast } from "sonner";
import { obj, str, type Obj } from "@/lib/gestao/mapping";
import { P } from "@/lib/gestao/product";
import { cn } from "@/lib/utils";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { Btn, Card, copy } from "@/components/imobgrowth/app/ui";
import { Act, EditButton, Kicker } from "../market/parts";
import { FIELDS, type Edit, type Target } from "./model";

type Block = { title: string; body: string };

/** `offerSheet` separa os blocos com "### Título". */
const blocksOf = (markdown: string): Block[] =>
  markdown.split(/^### /m).filter((b) => b.trim()).map((b) => {
    const [title, ...rest] = b.split("\n");
    return { title, body: rest.join("\n").trim() };
  });

const bold = (line: string) => line.split("**").map((part, i) => (i % 2 ? <b key={i}>{part}</b> : part));

/** Só o Markdown que a folha usa: parágrafos, listas e negrito. */
function Rich({ body }: { body: string }) {
  return (
    <div className="space-y-1">
      {body.split("\n").filter((l) => l.trim()).map((line, i) => line.startsWith("- ")
        ? <p key={i} className="flex gap-2"><span aria-hidden>•</span><span>{bold(line.slice(2))}</span></p>
        : <p key={i}>{bold(line)}</p>)}
    </div>
  );
}

export function Sheet({ title, markdown, edit, onPitch }: { title: string; markdown: string; edit: Edit; onPitch: () => void }) {
  const blocks = blocksOf(markdown);
  return (
    <Act id="folha" step={6} title="A folha" question={`O que o ${P.customer} lê.`}
      action={
        <div className="flex flex-wrap gap-2">
          <Btn variant="ghost" disabled={!blocks.length} onClick={() => void copy(`# ${title}\n\n${markdown}`, (m) => toast.success(m))}><Copy className="size-4" /> Copiar</Btn>
          <Btn variant="ghost" onClick={() => edit("client_page")}>Editar</Btn>
          <Btn disabled={!blocks.length} onClick={onPitch}><Presentation className="size-4" /> Modo pitch</Btn>
        </div>
      }>
      <article className="mx-auto max-w-2xl space-y-5 rounded-lg border-t-8 border-primary bg-white p-6 text-sm text-zinc-800 shadow-2xl md:p-10">
        <h3 className="text-2xl font-black tracking-tight text-zinc-950">{title}</h3>
        {!blocks.length && <p className="text-zinc-500">A folha ainda está em branco.</p>}
        {blocks.map((b) => (
          <section key={b.title} className="space-y-1.5">
            <h4 className="border-b border-zinc-200 pb-1 text-[11px] font-black uppercase tracking-[0.2em] text-zinc-500">{b.title}</h4>
            <Rich body={b.body} />
          </section>
        ))}
      </article>
    </Act>
  );
}

/** Um bloco da folha por tela. Custo, margem e premissas não entram em `offerSheet`. */
export function Pitch({ title, markdown, onClose }: { title: string; markdown: string; onClose: () => void }) {
  const blocks = blocksOf(markdown);
  const [index, setIndex] = useState(0);
  const go = (step: number) => setIndex((i) => Math.min(blocks.length - 1, Math.max(0, i + step)));
  const block = blocks[index];
  return (
    <Dialog open onOpenChange={(v) => !v && onClose()}>
      <DialogContent aria-describedby={undefined}
        className="left-0 top-0 flex h-dvh w-screen max-w-none translate-x-0 translate-y-0 flex-col rounded-none p-6 sm:max-w-none md:p-12"
        onKeyDown={(e) => {
          if (e.key === "ArrowRight" || e.key === " ") { e.preventDefault(); go(1); }
          if (e.key === "ArrowLeft") go(-1);
        }}>
        <div aria-hidden className="pointer-events-none absolute inset-0 bg-gradient-to-br from-primary/25 via-transparent to-transparent" />
        <DialogTitle className="relative text-xs font-black uppercase tracking-[0.3em] text-primary">{title}</DialogTitle>
        <div className="relative flex min-h-0 flex-1 overflow-y-auto">
          <AnimatePresence mode="wait">
            {block && (
              <motion.div key={index} initial={{ opacity: 0, x: 40 }} animate={{ opacity: 1, x: 0 }} exit={{ opacity: 0, x: -40 }}
                className="m-auto w-full max-w-4xl space-y-6">
                <h2 className="text-4xl font-black tracking-tight md:text-6xl">{block.title}</h2>
                <div className="text-lg leading-relaxed md:text-2xl"><Rich body={block.body} /></div>
              </motion.div>
            )}
          </AnimatePresence>
        </div>
        <div className="relative flex items-center justify-between gap-3">
          <Btn variant="ghost" aria-label="Anterior" disabled={index === 0} onClick={() => go(-1)}><ChevronLeft className="size-5" /></Btn>
          <div className="flex gap-1.5">
            {blocks.map((b, i) => (
              <button key={b.title} type="button" aria-label={b.title} aria-current={i === index ? "step" : undefined} onClick={() => setIndex(i)}
                className={cn("h-2 cursor-pointer rounded-full transition-all", i === index ? "w-8 bg-primary" : "w-2 bg-muted-foreground/40")} />
            ))}
          </div>
          <Btn variant="ghost" aria-label="Próximo" disabled={index >= blocks.length - 1} onClick={() => go(1)}><ChevronRight className="size-5" /></Btn>
        </div>
      </DialogContent>
    </Dialog>
  );
}

function Private({ title, target, value, keys, edit }: { title: string; target: Target; value: Obj; keys: string[]; edit: Edit }) {
  const fields = FIELDS[target].fields.filter(([k]) => keys.includes(k));
  return (
    <div className="space-y-2 rounded-xl border border-border p-4">
      <div className="flex items-center justify-between gap-2">
        <h3 className="font-bold">{title}</h3>
        <EditButton label={`Editar ${title}`} onClick={() => edit(target, keys)} />
      </div>
      <dl className="space-y-2 text-sm">
        {fields.map(([k, label, kind]) => {
          const text = typeof kind === "object" ? (kind[str(value[k])] ?? str(value[k])) : str(value[k]);
          return (
            <div key={k}>
              <dt className="text-xs text-muted-foreground">{label}</dt>
              <dd className={cn("whitespace-pre-wrap break-words", !text && "text-muted-foreground")}>{text || "—"}</dd>
            </div>
          );
        })}
      </dl>
    </div>
  );
}

const keysOf = (target: Target) => FIELDS[target].fields.map(([k]) => k);

export function Backstage({ offer, edit }: { offer: Obj; edit: Edit }) {
  const one = obj(offer.one_sentence_offer);
  return (
    <Card className="border-dashed">
      <details className="group">
        <summary className="flex cursor-pointer list-none items-center gap-3">
          <Lock aria-hidden className="size-5 text-primary" />
          <div className="flex-1">
            <Kicker>Bastidores</Kicker>
            <p className="text-sm text-muted-foreground">Custo, margem, premissas e estratégia. O cliente nunca vê.</p>
          </div>
          <ChevronDown aria-hidden className="size-4 shrink-0 transition-transform group-open:rotate-180" />
        </summary>
        <div className="mt-4 grid items-start gap-3 md:grid-cols-2">
          <Private title="Monetização" target="monetization" value={obj(one.monetization)} keys={keysOf("monetization")} edit={edit} />
          <Private title="Premissas internas" target="client_page" value={obj(one.client_page)} keys={["assumptions"]} edit={edit} />
          <Private title="Estratégia da oferta" target="offer" value={offer} keys={["description", "positioning", "personality", "status", "notes"]} edit={edit} />
          <Private title={FIELDS.ai_first.title} target="ai_first" value={obj(one.ai_first)} keys={keysOf("ai_first")} edit={edit} />
        </div>
      </details>
    </Card>
  );
}
