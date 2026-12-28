"use client";

// Abas Oferta, Marca e Manuais do produto: os mesmos componentes do Posicionamento, gravando no produto.
import { BookOpen, Copy, Fingerprint, Gem, type LucideIcon } from "lucide-react";
import { MotionConfig } from "motion/react";
import { useState, type ReactNode } from "react";
import { toMarkdown } from "@/lib/gestao/ai";
import type { Market } from "@/lib/gestao/business";
import { obj, str, type Obj } from "@/lib/gestao/mapping";
import type { usePositioning } from "@/lib/gestao/positioning";
import { P } from "@/lib/gestao/product";
import { brandPrompt, manualsPrompt, mechanismOfferPrompt, parseBrand, parseManuals } from "@/lib/gestao/prompts/positioning";
import { EMPTY_OFFER, importProduct, type Product } from "@/lib/gestao/prompts/product-map";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { AiButton, ExportButton } from "../AiTools";
import { Hero } from "../brand/Hero";
import { Conduct, Message } from "../brand/Message";
import { BRAND, fieldsOf, isHex } from "../brand/model";
import { Soul } from "../brand/Soul";
import { Voice } from "../brand/Voice";
import { ManualsRoom } from "../manuals/ManualsRoom";
import { MANUALS, type ManualKey } from "../manuals/model";
import { FieldsModal, useSave } from "../mapping-parts";
import { ActNav } from "../market/parts";
import { OfferBoard } from "../offer/OfferRoom";

export type TabProps = {
  market: Market;
  product: Product;
  /** Grava o produto inteiro; lança erro se o servidor recusar. */
  onSave: (next: Product) => Promise<unknown>;
  /** Registros do Posicionamento, para a cópia inicial e o contexto da IA. */
  positioning: ReturnType<typeof usePositioning>;
};

/** Sobra do registro do Posicionamento que não faz sentido dentro do produto. */
const RECORD_KEYS = ["id", "_id", "entity", "infrastructure_id", "owner_email", "revision", "created_at", "updated_at"];
const content = (record: Obj) => Object.fromEntries(Object.entries(record).filter(([k]) => !RECORD_KEYS.includes(k)));

function Start({ icon: Icon, title, text, onCopy, busy, children }: {
  icon: LucideIcon; title: string; text: string; onCopy?: () => void; busy: boolean; children: ReactNode;
}) {
  return (
    <Card className="space-y-4 border-dashed border-primary/40 bg-gradient-to-br from-primary/10 to-card p-10 text-center">
      <Icon aria-hidden className="mx-auto size-12 text-primary" />
      <p className="text-2xl font-black tracking-tight">{title}</p>
      <p className="mx-auto max-w-md text-sm text-muted-foreground">{text}</p>
      <div className="flex flex-wrap justify-center gap-2">
        {children}
        {onCopy && <Btn variant="ghost" loading={busy} onClick={onCopy}><Copy className="size-4" />Copiar do Posicionamento</Btn>}
      </div>
    </Card>
  );
}

export function OfferTab({ market, product, onSave, positioning }: TabProps) {
  const { busy, save } = useSave();
  const source = positioning.offers[0];
  const offer = product.oferta ? obj(product.oferta) : undefined;
  const ai = (
    <AiButton title={`Oferta de ${product.nome}`} label="Prompt IA: oferta" allowReplace
      prompt={() => mechanismOfferPrompt({ infraName: product.nome, market, persona: positioning.personaRecord })}
      onImport={async (text, replace) => {
        await onSave(importProduct(product, text, replace));
        return "Oferta importada.";
      }} />
  );

  if (!offer) {
    return (
      <Start icon={Gem} title={`Qual é a oferta do ${product.nome}?`} text="Gere pela IA, comece em branco ou traga a oferta atual." busy={busy}
        onCopy={source && (() => void save(() => onSave({ ...product, oferta: content(source) }), "Oferta copiada."))}>
        {ai}
        <Btn loading={busy} onClick={() => void save(() => onSave({ ...product, oferta: { ...EMPTY_OFFER, name: `${product.nome} · Oferta` } }), "Oferta criada.")}>
          Criar em branco
        </Btn>
      </Start>
    );
  }

  return (
    <OfferBoard offer={offer} onSave={(patch) => onSave({ ...product, oferta: { ...offer, ...patch } })} infraName={product.nome}
      market={market} persona={positioning.personaRecord} mechanism={obj(offer.one_sentence_offer).mechanism} tools={ai} />
  );
}

const ACTS = [["alma", "Alma"], ["voz", "Voz"], ["mensagem", "Mensagem"], ["codigo", "Código"]] as const;
const LOOK: typeof BRAND = [["primary_color", "Cor principal (hex, sem #)"], ["logo_url", "Logo (endereço da imagem)"]];

export function BrandTab({ product, onSave, positioning }: TabProps) {
  const { busy, save } = useSave();
  const [editing, setEditing] = useState<{ keys?: string[] } | null>(null);
  const source = positioning.brand;
  const brand = product.marca ? obj(product.marca) : undefined;
  const offer = product.oferta ? obj(product.oferta) : undefined;
  const put = (patch: Obj) => save(() => onSave({ ...product, marca: { ...brand, ...patch } }));
  const edit = (keys?: string[]) => setEditing({ keys });
  const hex = str(brand?.primary_color).replace("#", "");

  const ai = (
    <AiButton title={`Marca de ${product.nome}`} label="Prompt IA: marca" allowReplace
      prompt={() => brandPrompt({ infraName: product.nome, offer, color: hex })}
      onImport={async (text, replace) => {
        const result = parseBrand(brand, text, replace);
        const color = result.color && (replace || !hex) ? result.color : hex;
        await onSave({ ...product, marca: { ...brand, ...result.values, name: str(result.values.name) || product.nome, primary_color: color } });
        return "Marca importada.";
      }} />
  );

  return (
    <MotionConfig reducedMotion="user">
      {brand ? (
        <>
          <div className="flex flex-wrap gap-2">
            {ai}
            <ExportButton title={`${product.nome} · Marca`} name={`marca_${product.nome}`} json={brand}
              body={toMarkdown(Object.fromEntries(BRAND.map(([k]) => [k, str(brand[k])])))} />
          </div>
          <Hero brand={brand} logo={str(brand.logo_url)} color={isHex(hex) ? `#${hex}` : P.primary} onEdit={edit} />
          <ActNav acts={ACTS} label="Atos da marca" />
          <Soul brand={brand} onEdit={edit} />
          <Voice brand={brand} onEdit={edit} />
          <Message brand={brand} onEdit={edit} />
          <Conduct brand={brand} onEdit={edit} />
        </>
      ) : (
        <Start icon={Fingerprint} title={`Qual é a marca do ${product.nome}?`} text="Gere pela IA, preencha à mão ou traga a marca atual." busy={busy}
          onCopy={source && (() => void save(() => onSave({ ...product, marca: content(source) }), "Marca copiada."))}>
          {ai}
          <Btn onClick={() => edit()}>Criar marca</Btn>
        </Start>
      )}

      {editing && (
        <FieldsModal title={brand ? "Editar marca" : "Nova marca"} fields={editing.keys ? fieldsOf(editing.keys) : [...BRAND, ...LOOK]}
          value={brand ?? { name: product.nome }} onSave={put} onClose={() => setEditing(null)} />
      )}
    </MotionConfig>
  );
}

export function ManualsTab({ product, onSave, positioning }: TabProps) {
  const { busy, save } = useSave();
  const source = positioning.manual;
  const manuals = obj(product.manuais);
  const texts = Object.fromEntries(MANUALS.map(([k]) => [k, str(manuals[k])])) as Record<ManualKey, string>;
  const body = MANUALS.filter(([k]) => texts[k]).map(([k, title]) => `## ${title}\n\n${texts[k]}`).join("\n\n");

  return (
    <>
      {!body && source && (
        <Start icon={BookOpen} title={`Como vender e operar o ${product.nome}?`} text="Traga os manuais atuais ou escreva os deste produto abaixo." busy={busy}
          onCopy={() => void save(() => onSave({ ...product, manuais: Object.fromEntries(MANUALS.map(([k]) => [k, str(source[k])])) }), "Manuais copiados.")}>
          {null}
        </Start>
      )}
      <ManualsRoom texts={texts}
        onSave={(patch) => onSave({ ...product, manuais: { ...manuals, ...patch } })}
        actions={
          <>
            <AiButton title={`Manuais de ${product.nome}`} label="Prompt IA: manuais" allowReplace
              prompt={() => manualsPrompt({ brand: product.marca ? obj(product.marca) : undefined, offer: product.oferta ? obj(product.oferta) : undefined, current: manuals })}
              onImport={async (text, replace) => {
                await onSave({ ...product, manuais: parseManuals(manuals, text, replace) });
                return "Manuais importados.";
              }} />
            <ExportButton title={`${product.nome} · Manuais`} name={`manuais_${product.nome}`} json={manuals} body={body} />
          </>
        } />
    </>
  );
}
