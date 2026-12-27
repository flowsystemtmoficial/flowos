"use client";

// Posicionamento: visão geral, marca e manuais.
import Link from "next/link";
import { useState, type ReactNode } from "react";
import { toast } from "sonner";
import { uploadImage } from "@/lib/imob-app/api";
import { toMarkdown } from "@/lib/gestao/ai";
import { list, obj, str, texts, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { brandContext, brandPrompt, manualsPrompt, parseBrand, parseManuals } from "@/lib/gestao/prompts/positioning";
import { included, offerSheet, saveRecord, sheet, sheetPrice, usePositioning } from "@/lib/gestao/positioning";
import { Btn, Card, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { AiButton, ExportButton } from "./AiTools";
import { FieldsSection, Section, useSave } from "./mapping-parts";
import { VisualIdentity, saveVisualIdentity, useVisualIdentity } from "./VisualIdentity";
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

const MANUALS: [string, string, string][] = [
  ["sales_script", "Roteiro de vendas", "Pergunta de abertura, conta do ganho e o que não prometer"],
  ["onboarding_plan", "Plano de onboarding", "A primeira semana e o que o painel mostra"],
  ["support_manual", "Manual de suporte", "Como atender e o que fazer quando algo falha"],
  ["legal_checklist", "Checklist jurídico", "Regras que todo canal precisa respeitar"],
];

export function PositioningScreen() {
  return (
    <PositioningPage title="Posicionamento" subtitle="Visão estratégica do posicionamento">
      {({ brand, manual, offers }) => {
        const offer = offers[0];
        const one = obj(offer?.one_sentence_offer);
        const price = sheetPrice(offer);
        const part = (v: unknown, gap: string) => str(v).replace(/[.;]+$/, "") || `[${gap}]`;
        const steps: [boolean, string, string][] = [
          [!!(str(brand?.master_message) && str(brand?.voice_tone)), "Definir a marca: mensagem-mestra e tom de voz", "marca"],
          [MANUALS.every(([k]) => str(manual?.[k])), "Completar os 4 manuais", "manuais"],
          [!!str(offer?.headline), "Escrever a promessa da oferta", "oferta"],
          [!!included(offer).length, "Listar o que está incluído na oferta", "oferta"],
          [!!(price && str(offer?.guarantee)), "Definir preço e garantia", "oferta"],
        ];
        const dates = [brand, manual, offer].map((r) => new Date(str(r?.updated_at)).getTime()).filter((t) => !Number.isNaN(t));
        const due = dates.length ? new Date(Math.max(...dates)) : null;
        due?.setMonth(due.getMonth() + 6);
        const overdue = !!due && due.getTime() <= new Date().setHours(23, 59, 59);
        const content = {
          marca: brand ? Object.fromEntries(BRAND.map(([k]) => [k, str(brand[k])])) : "",
          manuais: manual ? Object.fromEntries(MANUALS.map(([k]) => [k, str(manual[k])])) : "",
          oferta: offer ? offerSheet(offer) : "",
        };
        const body = Object.entries(content).map(([k, v]) => `## ${k[0].toUpperCase()}${k.slice(1)}\n\n${toMarkdown(v) || "_Ainda não preenchido._"}`).join("\n\n");
        return (
          <>
            {overdue && (
              <Card className="border-amber-500 text-sm">
                <b>Posicionamento com mais de 6 meses</b>
                <p>Venceu em {due!.toLocaleDateString("pt-BR")}. Revise marca, manuais e oferta.</p>
              </Card>
            )}
            <div>
              <ExportButton title={`${P.name} · Posicionamento`} name="imobgrowth_posicionamento" body={brand || manual || offer ? body : ""} json={content} />
            </div>
            <Card className="space-y-2">
              <p className="text-lg font-bold">{str(offer?.headline) || str(brand?.master_message) || "A promessa ainda não foi escrita."}</p>
              <p className="text-sm text-muted-foreground">
                Para {part(one.target, "público a definir")}, que sofre com {part(one.problem, "problema a definir")}, a{" "}
                {part(brand?.name, "marca a definir")} promete {part(offer?.headline, "promessa a escrever")}, por{" "}
                {part(price, "preço a definir")}, com {part(offer?.guarantee, "garantia a definir")}.
              </p>
              <p className="text-xs text-muted-foreground">{steps.filter((s) => s[0]).length} de {steps.length} definidos</p>
            </Card>
            <div className="grid gap-3 md:grid-cols-2">
              {steps.map(([done, text, path]) => (
                <Link key={text} href={`/gestao/${path}`} className="block">
                  <Card className="h-full text-sm hover:bg-muted">{done ? "✓" : "○"} {text}</Card>
                </Link>
              ))}
            </div>
            {!!sheet(offer).differentiator && <p className="text-sm text-muted-foreground">Diferencial: {str(sheet(offer).differentiator)}</p>}
            {!!list(offer?.plans).length && !!texts(offer?.bonuses).length && (
              <p className="text-sm text-muted-foreground">Bônus: {texts(offer?.bonuses).join(", ")}</p>
            )}
          </>
        );
      }}
    </PositioningPage>
  );
}

const BRAND: FieldDef[] = [
  ["name", "Nome da marca"], ["voice_tone", "Tom de voz", "long"], ["personality", "Personalidade (uma por linha)", "long"],
  ["keywords", "Palavras que falam com o cliente (uma por linha)", "long"], ["service_terms", "Palavras que descrevem o serviço (uma por linha)", "long"],
  ["avoid_terms", "Palavras a evitar (uma por linha)", "long"], ["master_message", "Mensagem-mestra", "long"],
  ["commercial_message", "Mensagem comercial", "long"], ["notes", "Observações internas", "long"],
];

export function BrandScreen() {
  return (
    <PositioningPage title="Marca" subtitle="Quem é e como fala">
      {(data) => <Brand {...data} />}
    </PositioningPage>
  );
}

function Brand({ brand, infraId, info, audience }: ReturnType<typeof usePositioning>) {
  const identity = useVisualIdentity();
  const { busy, save } = useSave();
  const [uploading, setUploading] = useState(false);
  const record = brand ?? { infrastructure_id: infraId, status: "ativa" };
  const put = (patch: Obj) => save(() => saveRecord("brand", record, patch));
  const sendLogo = async (file: File | undefined) => {
    if (!file) return;
    setUploading(true);
    try {
      await put({ logo_url: await uploadImage(file) });
    } catch (e) {
      toast.error((e as Error).message);
    }
    setUploading(false);
  };
  return (
    <>
      <div className="flex flex-wrap gap-2">
        <AiButton title="Prompt da marca" allowReplace
          prompt={() => brandPrompt({ ...info, ...audience, color: str(identity.data?.primaryColor) })}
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
      <FieldsSection title={str(brand?.name) || "Nova marca"} fields={BRAND} value={record} onSave={put} />
      {brand && (
        <Section title="Logo">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          {!!str(brand.logo_url) && <img src={str(brand.logo_url)} alt={`Logo ${str(brand.name)}`} className="h-24 w-auto rounded-lg" />}
          <input type="file" accept="image/*" aria-label="Enviar logo" disabled={busy || uploading}
            onChange={(e) => { void sendLogo(e.target.files?.[0]); e.target.value = ""; }} />
          {!!str(brand.logo_url) && <Btn variant="ghost" disabled={busy} onClick={() => { if (window.confirm("Remover a logo?")) void put({ logo_url: "" }); }}>Remover logo</Btn>}
        </Section>
      )}
      <VisualIdentity context={brandContext({ ...info, ...audience })} />
    </>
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
  const { save } = useSave();
  const record = manual ?? { infrastructure_id: infraId };
  return (
    <>
      <div className="flex flex-wrap gap-2">
        <AiButton title="Prompt dos manuais" allowReplace
          prompt={() => manualsPrompt({ ...info, ...audience, voice: str(brand?.voice_tone), master: str(brand?.master_message), avoid: str(brand?.avoid_terms), current: manual })}
          onImport={async (text, replace) => {
            await saveRecord("manual", record, parseManuals(manual, text, replace));
            return "Manuais importados.";
          }} />
        <ExportButton title={`${P.name} · Manuais`} name="imobgrowth_manuais" json={record}
          body={MANUALS.filter(([k]) => str(manual?.[k])).map(([k, title]) => `## ${title}\n\n${str(manual?.[k])}`).join("\n\n")} />
      </div>
      <div className="grid gap-3 lg:grid-cols-2">
        {MANUALS.map(([key, title, hint]) => (
          <FieldsSection key={key} title={title} hint={hint} fields={[[key, "Um item por linha", "long"]]} value={record}
            onSave={(patch) => save(() => saveRecord("manual", record, patch))} />
        ))}
      </div>
    </>
  );
}
