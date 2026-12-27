"use client";

// Mentor IA do ciclo, com as quatro Odisseias: a importação só completa o período escolhido.
import { MONTHS, type Ciclo } from "@/lib/gestao/ciclos";
import { periodName } from "@/lib/gestao/prompts/mentor-ano";
import { cyclePrompt, FULL_SCOPES, parseCycle } from "@/lib/gestao/prompts/mentor-geral";
import { useAln } from "@/lib/gestao/queries";
import { AiButton } from "../AiTools";
import { importScopes, useScopeYears } from "../OdisseiaScreen";
import { P } from "@/lib/gestao/product";

export function MentorButton({ ciclo, numero = 0, ano, unsaved }: { ciclo: Ciclo; numero?: number; ano: number; unsaved: boolean }) {
  // FULL_SCOPES é fixo por página: a ordem dos hooks não muda.
  // eslint-disable-next-line react-hooks/rules-of-hooks
  const loaded = FULL_SCOPES.map((s) => useScopeYears(s.produto));
  const queries = loaded.flat();
  const context = useAln<{ texto?: string }>("getOdisseiaContexto", { key: P.key, keys: ["imobgrowth", "growth-restaurante", "fightgrowth", "autogrowth"] });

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
      prompt={() => cyclePrompt(ciclo, numero, ano, loaded.map((scope) => scope.map((q) => q.data!)), context.data?.texto ?? "")} />
  );
}
