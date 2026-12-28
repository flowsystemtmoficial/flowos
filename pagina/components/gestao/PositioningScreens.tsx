"use client";

// Posicionamento: casca das telas e manuais. A visão fica em `vision/` e a marca em `brand/`.
import type { ReactNode } from "react";
import { str } from "@/lib/gestao/mapping";
import { manualsPrompt, parseManuals } from "@/lib/gestao/prompts/positioning";
import { saveRecord, usePositioning } from "@/lib/gestao/positioning";
import { Page, QueryState } from "@/components/imobgrowth/app/ui";
import { AiButton, ExportButton } from "./AiTools";
import { ManualsRoom } from "./manuals/ManualsRoom";
import { MANUALS, type ManualKey } from "./manuals/model";
import { P } from "@/lib/gestao/product";

export function PositioningPage({ title, subtitle, children }: {
  title: string; subtitle: string; children: (data: ReturnType<typeof usePositioning>) => ReactNode;
}) {
  const data = usePositioning();
  return (
    <Page title={title} subtitle={subtitle}>
      <QueryState q={data.ws} />
      <QueryState q={data.q} />
      {data.ws.data && !data.infraId && <p className="text-sm text-muted-foreground">Infraestrutura do {P.name} não encontrada.</p>}
      {data.ready && children(data)}
    </Page>
  );
}

export function ManualsScreen() {
  return (
    <PositioningPage title="Manuais" subtitle="Vendas, onboarding, suporte e jurídico">
      {(data) => <Manuals {...data} />}
    </PositioningPage>
  );
}

function Manuals({ manual, infraId, brand, info, audience }: ReturnType<typeof usePositioning>) {
  const record = manual ?? { infrastructure_id: infraId };
  return (
    <ManualsRoom
      texts={Object.fromEntries(MANUALS.map(([k]) => [k, str(manual?.[k])])) as Record<ManualKey, string>}
      onSave={(patch) => saveRecord("manual", record, patch)}
      actions={
        <>
          <AiButton title="Prompt dos manuais" allowReplace
            prompt={() => manualsPrompt({ ...info, ...audience, voice: str(brand?.voice_tone), master: str(brand?.master_message), avoid: str(brand?.avoid_terms), current: manual })}
            onImport={async (text, replace) => {
              await saveRecord("manual", record, parseManuals(manual, text, replace));
              return "Manuais importados.";
            }} />
          <ExportButton title={`${P.name} · Manuais`} name="imobgrowth_manuais" json={record}
            body={MANUALS.filter(([k]) => str(manual?.[k])).map(([k, title]) => `## ${title}\n\n${str(manual?.[k])}`).join("\n\n")} />
        </>
      } />
  );
}
