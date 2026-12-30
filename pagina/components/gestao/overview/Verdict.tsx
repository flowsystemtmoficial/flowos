"use client";

// O veredito: carimbo da decisão, riscos, o que validar e o plano de 30 dias.
import { AlertTriangle, SearchCheck } from "lucide-react";
import { motion } from "motion/react";
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import { SECTOR } from "@/lib/gestao/ai";
import type { Market } from "@/lib/gestao/business";
import { featureSheets } from "@/lib/gestao/features-context";
import { list, obj, saveDetails, str, texts } from "@/lib/gestao/mapping";
import { P } from "@/lib/gestao/product";
import { ENTRY_KEYS, VERDICTS, parseVerdict, verdictPrompt } from "@/lib/gestao/prompts/mapping";
import { cn } from "@/lib/utils";
import { AiButton } from "../AiTools";
import { Kicker } from "../market/parts";
import { VERDICT_ID, type Overview } from "./model";

const COLORS: Record<string, string> = { entrar: "#10B981", testar: "#F59E0B", nao_entrar: "#EF4444" };

/** O que o produto tem hoje; os catálogos de funcionalidades são só do ChefGrowth. */
function productSheet(market: Market) {
  if (P.id !== "chefgrowth") return SECTOR.productDoes;
  const sheets = featureSheets(market).map(({ surface, summary, body }) => `--- ${surface.toUpperCase()} ---\n${summary}\n\n${body}`);
  return `Tudo listado já existe no produto. "Não testado" quer dizer que ainda não provei que funciona, e não que falta construir.\n\n${sheets.join("\n\n")}`;
}

export function Verdict({ market, view, content, ready }: { market: Market; view: Overview; content: string; ready: boolean }) {
  const { verdict, focus } = view;
  const focusName = str(focus?.name);
  const key = str(verdict.veredito);
  const label = VERDICTS[key];
  const color = COLORS[key];
  const risks = texts(verdict.riscos), checks = texts(verdict.a_validar), plan = texts(verdict.proximos_passos);
  const ranking = list(verdict.ranking);
  return (
    <section id={VERDICT_ID} style={{ scrollMarginTop: "calc(var(--gestao-header, 56px) + 1rem)" }}>
      <Card className="space-y-5 p-5 md:p-7">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="text-xl font-black tracking-tight">Veredito</h2>
            <p className="text-sm text-muted-foreground">
              Mercado, nichos, dores, personas e concorrentes · {str(verdict.atualizado_em) ? `Decisão de ${str(verdict.atualizado_em)}` : "Entrar, testar antes ou não entrar?"}
            </p>
          </div>
          <AiButton title="Prompt do veredito" label={label ? "Rever com a IA" : "Pedir à IA"} prompt={() => verdictPrompt(P.name, content, productSheet(market))}
            hint={!ready ? "Preencha o mapeamento antes de pedir o veredito." : focusName ? undefined : "Sem nicho em foco: a decisão sai sobre o melhor nicho. Marque o foco em Nichos."}
            onImport={async (text) => {
              const next = parseVerdict(text, focusName);
              await saveDetails(market, { market_dossier_json: JSON.stringify(next) });
              return "Veredito salvo.";
            }} />
        </div>

        <div className="grid items-center gap-6 md:grid-cols-[auto_minmax(0,1fr)]">
          <motion.div key={key} initial={{ scale: 2.2, opacity: 0, rotate: -24 }} whileInView={{ scale: 1, opacity: 1, rotate: -6 }}
            viewport={{ once: true }} transition={{ type: "spring", stiffness: 220, damping: 16 }}
            className={cn("mx-auto flex min-h-24 min-w-52 items-center justify-center rounded-2xl border-4 px-6 py-4 text-center text-3xl font-black uppercase tracking-widest",
              !label && "border-dashed border-border text-lg text-muted-foreground")}
            style={label ? { color, borderColor: color, boxShadow: `0 0 32px ${color}55`, backgroundColor: `${color}14` } : undefined}>
            {label || "Aguardando decisão"}
          </motion.div>
          <p className="whitespace-pre-wrap text-sm leading-relaxed">
            {label ? str(verdict.por_que) : "Peça à IA para julgar o dossiê: ela devolve a decisão, os riscos, o que validar e os passos dos próximos 30 dias."}
          </p>
        </div>

        {label && !!ranking.length && (
          <div className="space-y-3">
            <Kicker>Ordem de ataque</Kicker>
            <ol className="space-y-2">
              {ranking.map((r, i) => (
                <li key={i} className="flex items-start gap-3 rounded-xl border border-border p-3">
                  <span className="flex size-8 shrink-0 items-center justify-center rounded-full border-2 border-primary text-xs font-black">{i + 1}</span>
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <p className="text-sm font-bold">{str(r.nicho)}</p>
                      {VERDICTS[str(r.veredito)] && <Pill color={COLORS[str(r.veredito)]}>{VERDICTS[str(r.veredito)]}</Pill>}
                    </div>
                    <p className="text-sm text-muted-foreground">{str(r.motivo)}</p>
                    {/* Vereditos salvos antes não trazem os critérios. */}
                    {!!Object.keys(obj(r.criterios)).length && (
                      <p className="mt-1 text-xs text-muted-foreground">
                        {ENTRY_KEYS.map(([k, name]) => `${obj(r.criterios)[k] === "passa" ? "✓" : "✗"} ${name}`).join(" · ")}
                      </p>
                    )}
                  </div>
                </li>
              ))}
            </ol>
          </div>
        )}

        {label && (risks.length || checks.length) > 0 && (
          <div className="grid gap-3 md:grid-cols-2">
            {([["Riscos", risks, AlertTriangle, "#EF4444"], ["A validar", checks, SearchCheck, "#38BDF8"]] as const).map(([title, items, Icon, tone]) => !!items.length && (
              <div key={title} className="rounded-xl p-4" style={{ backgroundColor: `${tone}12` }}>
                <p className="flex items-center gap-2 text-sm font-black"><Icon aria-hidden className="size-4" style={{ color: tone }} />{title}</p>
                <ul className="mt-2 list-disc space-y-1 pl-5 text-sm">{items.map((t, i) => <li key={i}>{t}</li>)}</ul>
              </div>
            ))}
          </div>
        )}

        {label && !!plan.length && (
          <div className="space-y-3">
            <Kicker>Plano de 30 dias</Kicker>
            <ol className="relative space-y-3 before:absolute before:top-4 before:bottom-4 before:left-4 before:w-0.5 before:bg-linear-to-b before:from-primary before:to-primary/20">
              {plan.map((t, i) => (
                <motion.li key={i} className="relative flex items-center gap-3"
                  initial={{ opacity: 0, x: -14 }} whileInView={{ opacity: 1, x: 0 }} viewport={{ once: true }} transition={{ delay: i * 0.08 }}>
                  <span className="z-10 flex size-8 shrink-0 items-center justify-center rounded-full border-2 border-primary bg-card text-xs font-black">{i + 1}</span>
                  <p className="text-sm">{t}</p>
                </motion.li>
              ))}
            </ol>
          </div>
        )}
      </Card>
    </section>
  );
}
