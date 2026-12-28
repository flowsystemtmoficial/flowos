"use client";

// Dossiê de um rival: cartão de batalha em cima, ficha editável embaixo.
import { Copy, ExternalLink } from "lucide-react";
import { useEffect, useRef, useState, type ReactNode } from "react";
import { toast } from "sonner";
import { API_URL, uploadImage } from "@/lib/imob-app/api";
import { list, obj, str, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card, copy } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";
import { FieldsSection, ListSection, Section } from "../mapping-parts";
import { LEVELS, faceOff, type Rival } from "./model";
import { Ring } from "./Rivals";

const PROFILE: FieldDef[] = [
  ["nome", "Nome"], ["site", "Site"], ["tipo", "Tipo"], ["forca", "Ponto forte", "long"], ["fraqueza", "Ponto fraco", "long"],
  ["brecha", "Brecha", "long"], ["copiar", "O que copiar", "long"],
];
const CHANNELS: FieldDef[] = [["instagram", "Instagram"], ["anuncios", "Anúncios", "long"], ["promessa", "Promessa", "long"], ["captacao", "Captação", "long"]];
const PLAN: FieldDef[] = [["nome", "Plano"], ["preco", "Preço"], ["setup", "Setup"], ["contrato", "Contrato"], ["inclui", "Inclui", "long"], ["url", "Link do preço"]];
const COMPLAINT: FieldDef[] = [["texto", "Reclamação", "long"], ["fonte", "Fonte"], ["url", "Link"]];

/** Só links web: o texto vem de IA ou digitado à mão. */
const webUrl = (v: string) => (/^https?:\/\//i.test(v) ? v : /^[\w-]+(\.[\w-]+)+(\/\S*)?$/.test(v) ? `https://${v}` : "");

export function Dossier({ rival, features, busy, onBack, onRemove, onUpdate, onRename }: {
  rival: Rival; features: Obj[]; busy: boolean; onBack: () => void; onRemove: () => void;
  onUpdate: (patch: Obj) => Promise<boolean>; onRename: (value: Obj) => Promise<boolean>;
}) {
  const current = rival.raw;
  const images = list(current.images);
  const [uploading, setUploading] = useState(false);
  const top = useRef<HTMLDivElement>(null);
  useEffect(() => top.current?.scrollIntoView({ block: "start" }), []);

  const addImages = async (files: ArrayLike<File> | null) => {
    if (!files?.length) return;
    setUploading(true);
    try {
      const sent: Obj[] = [];
      for (const file of Array.from(files)) sent.push({ id: (await uploadImage(file)).split("/").pop() ?? "", legenda: "" });
      await onUpdate({ images: [...images, ...sent] });
    } catch (e) {
      toast.error((e as Error).message);
    }
    setUploading(false);
  };

  const { ourWins, theirWins } = faceOff(current, features);
  const site = webUrl(str(current.site));
  const color = rival.level ? LEVELS[rival.level].color : "#64748B";
  const complaints = list(current.reclamacoes).map((c) => str(c.texto)).filter(Boolean);

  const pitch = () => [
    `${P.name} x ${rival.name}`,
    str(current.brecha) && `Como atacar: ${str(current.brecha)}`,
    ourWins.length > 0 && `Temos e eles não: ${ourWins.join(", ")}.`,
    str(current.fraqueza) && `Onde eles sangram: ${str(current.fraqueza)}`,
  ].filter(Boolean).join("\n");

  return (
    <>
      <div ref={top} className="flex scroll-mt-28 flex-wrap justify-between gap-2">
        <Btn variant="ghost" onClick={onBack}>‹ Voltar ao campo</Btn>
        <Btn variant="danger" loading={busy} onClick={onRemove}>Remover</Btn>
      </div>

      <Card className="relative overflow-hidden p-5 md:p-7">
        <div aria-hidden className="pointer-events-none absolute -right-20 -top-20 size-80 rounded-full blur-3xl" style={{ backgroundColor: `${color}26` }} />
        <div className="relative space-y-5">
          <div className="flex flex-wrap items-center gap-4">
            <Ring value={rival.arsenal} color={color} />
            <div className="min-w-0 flex-1">
              <div className="text-[11px] font-black uppercase tracking-[0.25em]" style={{ color }}>
                Dossiê · {rival.level ? LEVELS[rival.level].label : "Pouca informação"}
              </div>
              <h2 className="truncate text-3xl font-black tracking-tight md:text-4xl">{rival.name}</h2>
              <p className="flex flex-wrap items-center gap-x-3 text-sm text-muted-foreground">
                {str(current.tipo) && <span>{str(current.tipo)}</span>}
                <span>{rival.price === null ? "Preço oculto" : `A partir de ${money(rival.price)}`}</span>
                {site && <a href={site} target="_blank" rel="noreferrer" className="flex items-center gap-1 text-primary">Site <ExternalLink className="size-3.5" /></a>}
              </p>
            </div>
            <Btn onClick={() => void copy(pitch(), (m) => toast.success(m))}><Copy className="size-4" /> Copiar argumento de venda</Btn>
          </div>

          <div className="grid gap-3 md:grid-cols-2">
            <Intel title="Onde ele é forte" color="#F59E0B">{str(current.forca)}</Intel>
            <Intel title="Onde ele sangra" color="#EF4444">
              {(str(current.fraqueza) || complaints.length > 0) && (
                <>
                  {str(current.fraqueza) && <p>{str(current.fraqueza)}</p>}
                  {complaints.slice(0, 3).map((t, i) => <p key={i} className="text-muted-foreground">“{t}”</p>)}
                </>
              )}
            </Intel>
            <Intel title="Como atacar" color="var(--primary)">{str(current.brecha)}</Intel>
            <Intel title="O que roubar" color="#38BDF8">{str(current.copiar)}</Intel>
            <Intel title="Temos e ele não" color="#10B981">{ourWins.length > 0 && <Tags items={ourWins} color="#10B981" />}</Intel>
            <Intel title="Ele tem e nós não" color="#EF4444">{theirWins.length > 0 && <Tags items={theirWins} color="#EF4444" />}</Intel>
          </div>
        </div>
      </Card>

      <FieldsSection title="Ficha" fields={PROFILE} value={current} onSave={onRename} />
      <FieldsSection title="Canais" fields={CHANNELS} value={obj(current.canais)} onSave={(v) => onUpdate({ canais: v })} />
      <ListSection title="Planos e preços" fields={PLAN} items={current.planos} onSave={(v) => onUpdate({ planos: v })} />
      <ListSection title="Reclamações" fields={COMPLAINT} items={current.reclamacoes} onSave={(v) => onUpdate({ reclamacoes: v })} />
      <Section title="Prints" hint="Ctrl+V cola uma imagem da área de transferência">
        <PasteImages onPaste={addImages} />
        <input type="file" accept="image/*" multiple disabled={uploading || busy} aria-label="Enviar prints"
          onChange={(e) => { void addImages(e.target.files); e.target.value = ""; }} />
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {images.map((img) => (
            <div key={str(img.id)} className="space-y-1">
              <a href={`${API_URL}/uploads/${str(img.id)}`} target="_blank" rel="noreferrer">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={`${API_URL}/uploads/${str(img.id)}`} alt={str(img.legenda) || rival.name} className="h-40 w-full rounded-lg object-cover" />
              </a>
              <Btn variant="ghost" disabled={busy} onClick={() => {
                if (window.confirm("Remover este print?")) void onUpdate({ images: images.filter((i) => i !== img) });
              }}>Remover</Btn>
            </div>
          ))}
        </div>
      </Section>
    </>
  );
}

function PasteImages({ onPaste }: { onPaste: (files: File[]) => void }) {
  useEffect(() => {
    const listen = (e: ClipboardEvent) => {
      const files = Array.from(e.clipboardData?.files ?? []).filter((f) => f.type.startsWith("image/"));
      if (files.length) onPaste(files);
    };
    window.addEventListener("paste", listen);
    return () => window.removeEventListener("paste", listen);
  });
  return null;
}

function Intel({ title, color, children }: { title: string; color: string; children: ReactNode }) {
  return (
    <div className="space-y-1 rounded-xl border border-l-4 border-border bg-background/50 p-3 text-sm" style={{ borderLeftColor: color }}>
      <div className="text-[11px] font-black uppercase tracking-wider" style={{ color }}>{title}</div>
      {children || <p className="text-muted-foreground">Sem informação.</p>}
    </div>
  );
}

const Tags = ({ items, color }: { items: string[]; color: string }) => (
  <div className="flex flex-wrap gap-1.5">
    {items.map((i) => <span key={i} className="rounded-full px-2.5 py-0.5 text-xs font-semibold" style={{ backgroundColor: `${color}1f` }}>{i}</span>)}
  </div>
);
