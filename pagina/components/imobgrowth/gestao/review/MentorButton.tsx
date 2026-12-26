"use client";

// Mentor IA do ciclo, com as quatro Odisseias: a importação só completa o período escolhido.
import { MONTHS, type Ciclo } from "@/lib/imob-gestao/ciclos";
import { periodName } from "@/lib/imob-gestao/prompts/mentor-ano";
import { cyclePrompt, parseCycle } from "@/lib/imob-gestao/prompts/mentor-geral";
import { useAln } from "@/lib/imob-gestao/queries";
import { AiButton } from "../AiTools";
import { importScopes, useScopeYears } from "../OdisseiaScreen";

export function MentorButton({ ciclo, numero = 0, ano, unsaved }: { ciclo: Ciclo; numero?: number; ano: number; unsaved: boolean }) {
  const geral = useScopeYears(""), app = useScopeYears("app"), web = useScopeYears("web"), sites = useScopeYears("sites");
  const queries = [...geral, ...app, ...web, ...sites];
  const context = useAln<{ texto?: string }>("getOdisseiaContexto", { key: "imobgrowth", keys: ["imobgrowth", "growth-restaurante", "fightgrowth", "autogrowth"] });

  if (queries.some((q) => !q.data) || context.isLoading) {
    return <span className="text-sm text-muted-foreground">{queries.some((q) => q.error) ? "Mentor indisponível: não deu para carregar as Odisseias." : "Preparando o mentor…"}</span>;
  }

  const hint = [
    unsaved && "Há revisão não salva nesta tela: o mentor só lê o que já foi salvo.",
    context.error && "Não deu para carregar os dados do sistema. O prompt saiu sem eles.",
  ].filter(Boolean).join(" ");
  const short = ciclo === "ano" ? String(ano) : ciclo === "trimestre" ? `${numero}º tri` : ciclo === "mes" ? MONTHS[numero - 1] : `Semana ${numero}`;

  return (
    <AiButton label={`Mentor IA · ${short}`} title={`Mentor IA · ${periodName(ciclo, ano, numero)}`} hint={hint || undefined}
      onImport={(text) => importScopes(parseCycle(text, ciclo, ano, numero))}
      prompt={() => cyclePrompt(ciclo, numero, ano, [geral, app, web, sites].map((scope) => scope.map((q) => q.data!)), context.data?.texto ?? "")} />
  );
}
