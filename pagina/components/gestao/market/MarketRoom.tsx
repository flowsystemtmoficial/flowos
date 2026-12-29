"use client";

// Sala de Guerra do Mercado: os cinco atos, o salvamento e a navegação entre eles.
import { MotionConfig } from "motion/react";
import { useState } from "react";
import { toMarkdown } from "@/lib/gestao/ai";
import type { Market } from "@/lib/gestao/business";
import { marketMap, saveMarketMap, today, type Obj } from "@/lib/gestao/mapping";
import { P } from "@/lib/gestao/product";
import { importMarket, marketPrompt } from "@/lib/gestao/prompts/mapping";
import { AiButton, ExportButton } from "../AiTools";
import { FieldsModal, useSave } from "../mapping-parts";
import { CommandHeader, Target } from "./Command";
import { Journey } from "./Journey";
import { intel, type Edit } from "./model";
import { ActNav } from "./parts";
import { Rivals } from "./Rivals";
import { Territories } from "./Territories";
import { Verdict } from "./Verdict";

const ACTS = [["alvo", "Alvo"], ["territorios", "Territórios"], ["jornada", "Vazamentos"], ["batalha", "Batalha"], ["veredito", "Veredito"]] as const;

export function MarketRoom({ market }: { market: Market }) {
  const { save } = useSave();
  const [edit, setEdit] = useState<Edit | null>(null);
  const map = marketMap(market.details ?? {});
  const put = (patch: Obj) => save(() => saveMarketMap(market, { ...map, ...patch, atualizado_em: today() }));
  const hasData = intel(map).some((b) => b.done);
  const remove = edit?.remove;
  return (
    <MotionConfig reducedMotion="user">
      <CommandHeader map={map} onEdit={setEdit} actions={
        <>
          <AiButton title="Prompt do mapeamento de mercado" allowReplace prompt={() => marketPrompt(market)}
            onImport={async (text, replace) => {
              await saveMarketMap(market, importMarket(map, text, replace));
              return "Mercado importado.";
            }} />
          <ExportButton title={`Mercado · ${P.name}`} name={`${P.name}_mercado`} body={hasData ? toMarkdown(map) : ""} json={map} />
        </>
      } />
      <ActNav acts={ACTS} label="Atos do mercado" />
      <Target map={map} onEdit={setEdit} />
      <Territories map={map} onEdit={setEdit} />
      <Journey map={map} onEdit={setEdit} />
      <Rivals map={map} onEdit={setEdit} />
      <Verdict map={map} onEdit={setEdit} />
      {edit && (
        <FieldsModal title={edit.title} fields={edit.fields} value={edit.value} onClose={() => setEdit(null)}
          onSave={(v) => put(edit.save(map, v))}
          onDelete={remove ? () => put(remove(map)) : undefined} />
      )}
    </MotionConfig>
  );
}
