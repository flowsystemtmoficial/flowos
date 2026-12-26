"use client";

// Plano Odisseia do ImobGrowth (2027–2031), por produto. Cada gravação altera só os próprios campos.
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { toMarkdown } from "@/lib/imob-gestao/ai";
import { odisseiaExport, odisseiaPrompt, parseOdisseia, YEARS, PRODUCT_NAMES } from "@/lib/imob-gestao/prompts/odisseia";
import { useAln } from "@/lib/imob-gestao/queries";
import { obj, str, texts, type FieldDef, type Obj } from "@/lib/imob-gestao/mapping";
import { cn } from "@/lib/utils";
import { QueryState } from "../app/ui";
import { AiButton, ExportButton } from "./AiTools";
import { OdisseiaClear } from "./OdisseiaClear";
import { useSave } from "./mapping-parts";
import { OdisseiaMap } from "./OdisseiaMap";

export const SCOPES: [string, string][] = [["", "Geral"], ["app", "ImobGrowth App"], ["web", "ImobGrowth Web"], ["sites", "ImobGrowth Sites"]];
export const TARGETS: [string, string][] = [["objetivos", "Objetivos"], ["metas", "Metas"], ["projetos", "Projetos Alvo"]];
const MONTHS = ["Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"];
export const defaultYear = () => Math.min(2031, Math.max(2027, new Date().getFullYear()));

export function Chips<T extends string | number>({ options, value, onChange }: { options: [T, string][]; value: T; onChange: (v: T) => void }) {
  return (
    <div className="flex flex-wrap gap-2">
      {options.map(([key, label]) => (
        <button key={key} type="button" onClick={() => onChange(key)}
          className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs", key === value ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground")}>
          {label}
        </button>
      ))}
    </div>
  );
}
export const YearChips = ({ value, onChange }: { value: number; onChange: (v: number) => void }) => (
  <Chips options={YEARS.map((y) => [y, String(y)] as [number, string])} value={value} onChange={onChange} />
);

export function useOdisseia(produto: string, ano: number) {
  const q = useAln<Obj>("getBuOdisseia", { key: "imobgrowth", produto, ano });
  return { q, temas: obj(q.data?.temasTrimestres), palavra: str(q.data?.palavra) };
}

export const saveOdisseia = (produto: string, ano: number, acao: string, data: Obj) =>
  mutate("alinhamento:saveBuOdisseia", { ...data, key: "imobgrowth", produto, ano, acao });

/** Os cinco anos de um escopo. YEARS tem tamanho fixo: a ordem dos hooks não muda. */
export function useScopeYears(produto: string) {
  const y1 = useOdisseia(produto, YEARS[0]), y2 = useOdisseia(produto, YEARS[1]), y3 = useOdisseia(produto, YEARS[2]);
  const y4 = useOdisseia(produto, YEARS[3]), y5 = useOdisseia(produto, YEARS[4]);
  return [y1, y2, y3, y4, y5].map((y) => y.q);
}

/** Grava a resposta de um mentor escopo a escopo; em falha, diz o que já entrou. */
export async function importScopes(scopes: { produto: string; label: string; anos: unknown[] }[]) {
  const saved: string[] = [];
  for (const { produto, label, anos } of scopes) {
    try {
      await mutate("alinhamento:importBuOdisseia", { key: "imobgrowth", produto, anos, replace: false });
    } catch (err) {
      const reason = err instanceof Error ? err.message : "erro desconhecido";
      throw new Error(`${label} falhou: ${reason}${saved.length ? ` Já gravado: ${saved.join(", ")}.` : ""}`);
    }
    saved.push(label);
  }
  return `Atualizado: ${saved.join(", ")}.`;
}

export const targetFields: FieldDef[] = TARGETS.map(([k, l]) => [k, `${l} (até 6, um por linha)`, "lines"]);
export const targetsOf = (temas: Obj, t: number) => Object.fromEntries(TARGETS.map(([k]) => [k, texts(temas[`${k}_q${t}`])]));

export function OdisseiaScreen() {
  const [produto, setProduto] = useState("");
  // Ocupa tudo abaixo do cabeçalho; a margem negativa anula o `pb-20` do <main>.
  return (
    <div className="-mb-20 flex h-[calc(100dvh-var(--gestao-header,4rem))] flex-col">
      <Overview key={produto} produto={produto} onProduto={setProduto} />
    </div>
  );
}

/** Os 5 anos num relance: tema e quantos trimestres já têm conteúdo. */
function YearsMap({ anos }: { anos: Obj[] }) {
  return (
    <ol className="grid grid-cols-2 gap-2 sm:grid-cols-5" aria-label="Situação dos 5 anos">
      {YEARS.map((year) => {
        const found = anos.find((a) => a.ano === year);
        const filled = ((found?.trimestres ?? []) as Obj[]).map((t) => t.trimestre);
        return (
          <li key={year} className={cn("min-w-0 rounded-lg border p-2", found ? "border-primary/50 bg-primary/5" : "border-dashed border-border")}>
            <p className="text-sm font-bold">{year}</p>
            <p className="truncate text-xs text-muted-foreground" title={str(found?.tema)}>{str(found?.tema) || "sem tema"}</p>
            <div className="mt-2 flex gap-1" role="img" aria-label={`${filled.length} de 4 trimestres preenchidos`}>
              {[1, 2, 3, 4].map((q) => <span key={q} className={cn("h-1.5 flex-1 rounded-full", filled.includes(q) ? "bg-primary" : "bg-muted")} />)}
            </div>
          </li>
        );
      })}
    </ol>
  );
}

/** A barra (produto, prompt de IA, importação e exportação) e os 5 anos desenhados. */
function Overview({ produto, onProduto }: { produto: string; onProduto: (v: string) => void }) {
  const { save } = useSave();
  // YEARS tem tamanho fixo: a ordem dos hooks não muda.
  const y1 = useOdisseia(produto, YEARS[0]), y2 = useOdisseia(produto, YEARS[1]), y3 = useOdisseia(produto, YEARS[2]);
  const y4 = useOdisseia(produto, YEARS[3]), y5 = useOdisseia(produto, YEARS[4]);
  const queries = [y1, y2, y3, y4, y5].map((y) => y.q);
  const context = useAln<{ texto?: string }>("getOdisseiaContexto", { key: "imobgrowth", keys: ["imobgrowth", "growth-restaurante", "fightgrowth", "autogrowth"] });
  const pending = queries.find((q) => !q.data);
  const years = pending ? [] : queries.map((q) => q.data!);
  const anos = pending ? [] : odisseiaExport(years);
  const title = produto ? `ImobGrowth · ${PRODUCT_NAMES[produto]}` : "ImobGrowth";

  const importPlan = async (text: string, replace: boolean) => {
    const parsed = parseOdisseia(text);
    await mutate("alinhamento:importBuOdisseia", { key: "imobgrowth", produto, anos: parsed, replace });
    return replace ? "Odisseia substituída pela importação." : "Odisseia mesclada com a importação.";
  };

  return (
    <>
      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-border px-4 py-2">
        <Chips options={SCOPES} value={produto} onChange={onProduto} />
        {!pending && (
          <div className="flex flex-wrap items-center gap-2">
            {context.isLoading ? (
              <span className="text-sm text-muted-foreground">Reunindo os dados do sistema…</span>
            ) : (
              <AiButton title={`Prompt IA · Odisseia ${title}`} allowReplace onImport={importPlan} header={<YearsMap anos={anos} />}
                hint={context.error ? "Não deu para carregar os dados do sistema. O prompt saiu sem eles." : undefined}
                prompt={() => odisseiaPrompt(produto, years, context.data?.texto ?? "")} />
            )}
            <ExportButton title={`Odisseia · ${title}`} name={`odisseia_${title}`} json={{ anos }}
              body={anos.map((a) => `## ${a.ano}\n\n${toMarkdown({ ...a, ano: "" })}`).join("\n\n")} />
            <OdisseiaClear produto={produto} title={title} anos={anos} />
          </div>
        )}
      </div>
      {pending ? (
        <QueryState q={pending} />
      ) : (
        <OdisseiaMap years={years} onSave={(ano, acao, data) => save(() => saveOdisseia(produto, ano, acao, data))} />
      )}
    </>
  );
}
