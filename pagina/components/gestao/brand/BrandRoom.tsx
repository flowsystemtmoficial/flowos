"use client";

// Sala da Marca: o manifesto e os cinco atos.
import { Fingerprint } from "lucide-react";
import { MotionConfig } from "motion/react";
import { useState } from "react";
import { toMarkdown } from "@/lib/gestao/ai";
import { str, type Obj } from "@/lib/gestao/mapping";
import { saveRecord, usePositioning } from "@/lib/gestao/positioning";
import { brandContext, brandPrompt, parseBrand } from "@/lib/gestao/prompts/positioning";
import { P } from "@/lib/gestao/product";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { AiButton, ExportButton } from "../AiTools";
import { FieldsModal, useSave } from "../mapping-parts";
import { ActNav } from "../market/parts";
import { PositioningPage } from "../PositioningScreens";
import { saveVisualIdentity, useVisualIdentity } from "../VisualIdentity";
import { Hero } from "./Hero";
import { Conduct, Message } from "./Message";
import { BRAND, fieldsOf, isHex } from "./model";
import { Showcase } from "./Showcase";
import { Soul } from "./Soul";
import { Voice } from "./Voice";

const ACTS = [["alma", "Alma"], ["voz", "Voz"], ["mensagem", "Mensagem"], ["codigo", "Código"], ["vitrine", "Vitrine"]] as const;

export function BrandScreen() {
  return (
    <PositioningPage title="Marca" subtitle="Quem é e como fala">
      {(data) => <Brand {...data} />}
    </PositioningPage>
  );
}

function Brand({ brand, infraId, info, audience, offers }:ReturnType<typeof usePositioning>) {
  const identity = useVisualIdentity();
  const { save } = useSave();
  const [editing, setEditing] = useState<{ keys?: string[] } | null>(null);
  const record: Obj = brand ?? { infrastructure_id: infraId, status: "ativa" };
  const put = (patch: Obj) => save(() => saveRecord("brand", record, patch));
  const edit = (keys?: string[]) => setEditing({ keys });
  const hex = str(identity.data?.primaryColor).replace("#", "");
  const color = isHex(hex) ? `#${hex}` : P.primary;
  const logo = str(identity.data?.logoUrl) || str(brand?.logo_url);

  return (
    <MotionConfig reducedMotion="user">
      <div className="flex flex-wrap gap-2">
        <AiButton title="Prompt da marca" allowReplace
          prompt={() => brandPrompt({ infraName: info.infraName, offer: offers[0], color: str(identity.data?.primaryColor) })}
          onImport={async (text, replace) => {
            const result = parseBrand(brand, text, replace);
            await saveRecord("brand", record, { ...result.values, name: str(result.values.name) || info.infraName });
            if (result.name || result.color) {
              await saveVisualIdentity({ ...(result.color ? { primaryColor: result.color } : {}), ...(result.name ? { displayName: result.name.slice(0, 60) } : {}) });
              return "Marca importada. Nome e cor do app atualizados.";
            }
            return "Marca importada.";
          }} />
        <ExportButton title={`${P.name} · Marca`} name="imobgrowth_marca" json={record}
          body={brand ? toMarkdown(Object.fromEntries(BRAND.map(([k]) => [k, str(brand[k])]))) : ""} />
      </div>

      {brand ? (
        <>
          <Hero brand={brand} logo={logo} color={color} onEdit={edit} />
          <ActNav acts={ACTS} label="Atos da marca" />
          <Soul brand={brand} onEdit={edit} />
          <Voice brand={brand} onEdit={edit} />
          <Message brand={brand} onEdit={edit} />
          <Conduct brand={brand} onEdit={edit} />
        </>
      ) : (
        <Card className="space-y-3 border-dashed border-primary/40 bg-gradient-to-br from-primary/10 to-card p-10 text-center">
          <Fingerprint aria-hidden className="mx-auto size-12 text-primary" />
          <p className="text-2xl font-black tracking-tight">Qual é a sua marca?</p>
          <p className="mx-auto max-w-md text-sm text-muted-foreground">
            Gere pelo Prompt IA acima ou comece a preencher à mão.
          </p>
          <Btn onClick={() => edit()}>Criar marca</Btn>
        </Card>
      )}

      <Showcase step={brand ? 5 : 1} context={brandContext({ ...info, ...audience })} fallbackLogo={str(brand?.logo_url)} onLogoRemoved={() => put({ logo_url: "" })} />

      {editing && (
        <FieldsModal title={brand ? "Editar marca" : "Nova marca"} fields={fieldsOf(editing.keys)} value={record}
          onSave={put} onClose={() => setEditing(null)} />
      )}
    </MotionConfig>
  );
}
