"use client";

// Plano Odisseia do ImobGrowth (2027–2031), por produto. Cada gravação altera só os próprios campos.
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { toMarkdown } from "@/lib/imob-gestao/ai";
import { odisseiaExport, odisseiaPrompt, parseOdisseia, YEARS } from "@/lib/imob-gestao/prompts/odisseia";
import { useAln } from "@/lib/imob-gestao/queries";
import { obj, str, texts, type FieldDef, type Obj } from "@/lib/imob-gestao/mapping";
import { cn } from "@/lib/utils";
import { Btn, Page, QueryState } from "../app/ui";
import { AiButton, ExportButton } from "./AiTools";
import { FieldsSection, Section, useSave } from "./mapping-parts";
import { OdisseiaMap } from "./OdisseiaMap";

export const SCOPES: [string, string][] = [["", "Geral"], ["app", "ImobGrowth App"], ["sites", "ImobGrowth Sites"]];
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

export const targetFields: FieldDef[] = TARGETS.map(([k, l]) => [k, `${l} (até 6, um por linha)`, "lines"]);
export const targetsOf = (temas: Obj, t: number) => Object.fromEntries(TARGETS.map(([k]) => [k, texts(temas[`${k}_q${t}`])]));

export function OdisseiaScreen() {
  const [ano, setAno] = useState(defaultYear);
  const [produto, setProduto] = useState("");
  return (
    <Page title="Odisseia" subtitle="Plano 2027–2031">
      <YearChips value={ano} onChange={setAno} />
      <Chips options={SCOPES} value={produto} onChange={setProduto} />
      <Overview key={produto} produto={produto} />
      <Year key={`${ano}-${produto}`} ano={ano} produto={produto} />
    </Page>
  );
}

/** Os 5 anos desenhados, o prompt de IA, a importação e a exportação. */
function Overview({ produto }: { produto: string }) {
  const { save } = useSave();
  // YEARS tem tamanho fixo: a ordem dos hooks não muda.
  const y1 = useOdisseia(produto, YEARS[0]), y2 = useOdisseia(produto, YEARS[1]), y3 = useOdisseia(produto, YEARS[2]);
  const y4 = useOdisseia(produto, YEARS[3]), y5 = useOdisseia(produto, YEARS[4]);
  const queries = [y1, y2, y3, y4, y5].map((y) => y.q);
  const context = useAln<{ texto?: string }>("getOdisseiaContexto", { key: "imobgrowth", keys: ["imobgrowth", "growth-restaurante", "fightgrowth", "autogrowth"] });
  const pending = queries.find((q) => !q.data);
  if (pending) return <QueryState q={pending} />;
  const years = queries.map((q) => q.data!);
  const anos = odisseiaExport(years);
  const title = `ImobGrowth${produto ? ` · ${produto === "app" ? "App" : "Sites"}` : ""}`;

  const importPlan = async (text: string, replace: boolean) => {
    const parsed = parseOdisseia(text);
    await mutate("alinhamento:importBuOdisseia", { key: "imobgrowth", produto, anos: parsed, replace });
    return replace ? "Odisseia substituída pela importação." : "Odisseia mesclada com a importação.";
  };

  return (
    <>
      <div className="flex flex-wrap items-center gap-2">
        {context.isLoading ? (
          <span className="text-sm text-muted-foreground">Reunindo os dados do sistema…</span>
        ) : (
          <AiButton title={`Prompt IA · Odisseia ${title}`} allowReplace onImport={importPlan}
            hint={context.error ? "Não deu para carregar os dados do sistema. O prompt saiu sem eles." : undefined}
            prompt={() => odisseiaPrompt(produto, years, context.data?.texto ?? "")} />
        )}
        <ExportButton title={`Odisseia · ${title}`} name={`odisseia_${title}`} json={{ anos }}
          body={anos.map((a) => `## ${a.ano}\n\n${toMarkdown({ ...a, ano: "" })}`).join("\n\n")} />
      </div>
      <OdisseiaMap years={years} onSave={(ano, acao, data) => save(() => saveOdisseia(produto, ano, acao, data))} />
    </>
  );
}

function Year({ ano, produto }: { ano: number; produto: string }) {
  const { q, temas, palavra } = useOdisseia(produto, ano);
  const { save } = useSave();
  const [showWeeks, setShowWeeks] = useState(false);
  const put = (acao: string, data: Obj) => save(() => saveOdisseia(produto, ano, acao, data));
  if (!q.data) return <QueryState q={q} />;
  return (
    <>
      <FieldsSection title={palavra || `Tema de ${ano}`} fields={[["palavra", "Tema do ano"], ["direcionamentoCentral", "Direcionamento central", "long"]]}
        value={{ palavra, direcionamentoCentral: temas.dir_ano }} onSave={(v) => put("salvarAnoRegistro", v)} />
      <div className="grid gap-3 lg:grid-cols-2">
        {[1, 2, 3, 4].map((t) => (
          <div key={t} className="space-y-3">
            <FieldsSection title={`${t}º trimestre`} fields={[["tema", "Tema (obrigatório)"], ["papelEstrategico", "Papel estratégico", "long"], ["focoDominante", "Foco dominante", "long"]]}
              value={{ tema: temas[String(t)], papelEstrategico: temas[`papel_${t}`], focoDominante: temas[`foco_${t}`] }}
              onSave={(v) => put("salvarTemaTrimestre", { ...v, trimestre: t })} />
            <FieldsSection title={`Alvos do ${t}º trimestre`} fields={targetFields} value={targetsOf(temas, t)}
              onSave={(v) => put("salvarEstrategiaTrimestre", { ...v, trimestre: t })} />
          </div>
        ))}
      </div>
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {MONTHS.map((month, i) => {
          const m = i + 1;
          return (
            <FieldsSection key={month} title={month} fields={[["tema", "Tema"], ["marco", "Marco", "long"], ["revisao", "Revisão", "long"]]}
              value={{ tema: temas[`mes_${m}_tema`], marco: temas[`mes_${m}_marco`], revisao: temas[`mes_${m}_revisao`] }}
              onSave={(v) => put("salvarMesOdisseia", { ...v, mes: m })} />
          );
        })}
      </div>
      <Btn variant="ghost" onClick={() => setShowWeeks(!showWeeks)}>{showWeeks ? "Ocultar semanas" : "Mostrar semanas"}</Btn>
      {showWeeks && (
        <Section title="Alvo de cada semana" hint="Salva ao sair do campo">
          <div className="grid gap-2 md:grid-cols-2">
            {Array.from({ length: 53 }, (_, i) => i + 1).map((s) => (
              <label key={s} className="flex items-center gap-2 text-sm">
                <span className="w-10 text-muted-foreground">S{s}</span>
                <input className="w-full rounded-lg border border-border bg-transparent px-2 py-1" maxLength={160} defaultValue={str(temas[`sem_${s}_alvo`])}
                  onBlur={(e) => { if (e.target.value.trim() !== str(temas[`sem_${s}_alvo`])) void put("salvarSemanaOdisseia", { semana: s, alvo: e.target.value }); }} />
              </label>
            ))}
          </div>
        </Section>
      )}
    </>
  );
}
