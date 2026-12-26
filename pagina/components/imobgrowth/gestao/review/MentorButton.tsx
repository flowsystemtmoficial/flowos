"use client";

// Mentor IA do ciclo: mesmo modal das outras telas; a importação só completa o período escolhido.
import { mutate } from "@/lib/imob-app/api";
import { MONTHS, type Ciclo } from "@/lib/imob-gestao/ciclos";
import { mentorPrompt, parseMentor, periodName } from "@/lib/imob-gestao/prompts/mentor-ano";
import { YEARS } from "@/lib/imob-gestao/prompts/odisseia";
import { useAln } from "@/lib/imob-gestao/queries";
import { AiButton } from "../AiTools";
import { useOdisseia } from "../OdisseiaScreen";

export function MentorButton({ ciclo, numero = 0, produto, ano, unsaved }: {
  ciclo: Ciclo; numero?: number; produto: string; ano: number; unsaved: boolean;
}) {
  // YEARS tem tamanho fixo: a ordem dos hooks não muda.
  const y1 = useOdisseia(produto, YEARS[0]), y2 = useOdisseia(produto, YEARS[1]), y3 = useOdisseia(produto, YEARS[2]);
  const y4 = useOdisseia(produto, YEARS[3]), y5 = useOdisseia(produto, YEARS[4]);
  const queries = [y1, y2, y3, y4, y5].map((y) => y.q);
  const context = useAln<{ texto?: string }>("getOdisseiaContexto", { key: "imobgrowth", keys: ["imobgrowth", "growth-restaurante", "fightgrowth", "autogrowth"] });

  if (queries.some((q) => !q.data) || context.isLoading) {
    return <span className="text-sm text-muted-foreground">{queries.some((q) => q.error) ? "Mentor indisponível: não deu para carregar os cinco anos." : "Preparando o mentor…"}</span>;
  }

  const importPlan = async (text: string) => {
    await mutate("alinhamento:importBuOdisseia", { key: "imobgrowth", produto, anos: parseMentor(text, ciclo, ano, numero), replace: false });
    return `Plano atualizado: ${periodName(ciclo, ano, numero)}.`;
  };
  const hint = [
    unsaved && "Há revisão não salva nesta tela: o mentor só lê o que já foi salvo.",
    context.error && "Não deu para carregar os dados do sistema. O prompt saiu sem eles.",
  ].filter(Boolean).join(" ");

  const short = ciclo === "ano" ? String(ano) : ciclo === "trimestre" ? `${numero}º tri` : ciclo === "mes" ? MONTHS[numero - 1] : `Semana ${numero}`;

  return (
    <AiButton label={`Mentor IA · ${short}`} title={`Mentor IA · ${periodName(ciclo, ano, numero)}`} hint={hint || undefined} onImport={importPlan}
      prompt={() => mentorPrompt(ciclo, numero, produto, ano, queries.map((q) => q.data!), context.data?.texto ?? "")} />
  );
}
