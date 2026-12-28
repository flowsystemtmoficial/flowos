"use client";

// O veredito do mercado: a cadeia de teses, as perguntas-chave e as fontes.
import { ChevronDown, ExternalLink } from "lucide-react";
import { motion } from "motion/react";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { QUESTIONS, THESES, list, obj, str, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { QUESTION, SOURCE, THESIS, editGroup, editItem, type OnEdit } from "./model";
import { Act, AddButton, EditButton, Kicker } from "./parts";

export function Verdict({ map, onEdit }: { map: Obj; onEdit: OnEdit }) {
  const theses = obj(map.teses);
  const answers = obj(map.perguntas);
  const sources = list(map.fontes);
  return (
    <Act id="veredito" step={5} title="O veredito do mercado" question="Por que entrar, em uma linha de raciocínio."
      action={<Btn variant="ghost" onClick={() => onEdit(editGroup(map, "teses", "Teses", THESIS))}>Editar teses</Btn>}>
      <ol className="relative space-y-3 before:absolute before:top-5 before:bottom-5 before:left-5 before:w-0.5 before:bg-linear-to-b before:from-primary/20 before:to-primary">
        {THESES.map(([key, label], i) => {
          const last = i === THESES.length - 1;
          return (
            <motion.li key={key} className="relative flex gap-3"
              initial={{ opacity: 0, x: -14 }} whileInView={{ opacity: 1, x: 0 }} viewport={{ once: true }} transition={{ delay: i * 0.08 }}>
              <span className={cn("z-10 flex size-10 shrink-0 items-center justify-center rounded-full border-2 border-primary text-sm font-black",
                last ? "bg-primary text-primary-foreground" : "bg-card")}>{i + 1}</span>
              <Card className={cn("flex-1", last && "border-primary/50 bg-primary/10")}>
                <Kicker>{label}</Kicker>
                <p className={cn("mt-1 whitespace-pre-wrap text-sm", last && "text-base font-bold", !str(theses[key]) && "text-muted-foreground")}>
                  {str(theses[key]) || "Tese ainda não escrita."}
                </p>
              </Card>
            </motion.li>
          );
        })}
      </ol>

      <Card className="space-y-1">
        <div className="flex items-center justify-between gap-2">
          <h3 className="font-bold">Perguntas-chave</h3>
          <EditButton label="Editar perguntas" onClick={() => onEdit(editGroup(map, "perguntas", "Perguntas-chave", QUESTION))} />
        </div>
        {QUESTIONS.map(([key, question], i) => (
          <details key={key} open={i === 0} className="group border-t border-border py-3">
            <summary className="flex cursor-pointer list-none items-center justify-between gap-3 text-sm font-semibold">
              {question}
              <ChevronDown aria-hidden className="size-4 shrink-0 text-muted-foreground transition-transform group-open:rotate-180" />
            </summary>
            <p className="mt-2 max-w-4xl whitespace-pre-wrap text-sm text-muted-foreground">{str(answers[key]) || "Sem resposta."}</p>
          </details>
        ))}
      </Card>

      <Card>
        <details className="group">
          <summary className="flex cursor-pointer list-none items-center justify-between gap-3 font-bold">
            Fontes ({sources.length})
            <ChevronDown aria-hidden className="size-4 shrink-0 text-muted-foreground transition-transform group-open:rotate-180" />
          </summary>
          <ul className="mt-3 grid gap-x-4 md:grid-cols-2">
            {sources.map((s, i) => {
              const url = str(s.url);
              const name = str(s.titulo) || url || "Sem título";
              return (
                <li key={i} className="flex items-center gap-1 border-t border-border py-1.5 text-sm">
                  {/^https?:\/\//i.test(url) ? (
                    <a href={url} target="_blank" rel="noreferrer" className="flex min-w-0 flex-1 items-center gap-1.5 hover:text-primary">
                      <span className="truncate">{name}</span>
                      <ExternalLink aria-hidden className="size-3 shrink-0" />
                    </a>
                  ) : <span className="min-w-0 flex-1 truncate">{name}</span>}
                  <span className="text-xs text-muted-foreground">{str(s.ano)}</span>
                  <EditButton label={`Editar ${name}`} onClick={() => onEdit(editItem(map, "fontes", "Fontes", SOURCE, i))} />
                </li>
              );
            })}
          </ul>
          <div className="mt-3 flex">
            <AddButton label="Fonte" onClick={() => onEdit(editItem(map, "fontes", "Fontes", SOURCE))} />
          </div>
        </details>
      </Card>
    </Act>
  );
}
