"use client";

// Concorrentes: fichas, planos, reclamações, prints e comparação de funcionalidades.
import { useEffect, useState } from "react";
import { toast } from "sonner";
import { API_URL, uploadImage } from "@/lib/imob-app/api";
import type { Market } from "@/lib/gestao/business";
import { addPlayers, competitorsPrompt, importCompetitors } from "@/lib/gestao/prompts/mapping";
import { AiButton } from "./AiTools";
import { FEATURE_STATES, competitorMap, list, marketMap, obj, saveCompetitors, str, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { Btn, Card, inputClass } from "@/components/imobgrowth/app/ui";
import { FieldsSection, ListSection, MarketPage, Section, useSave } from "./mapping-parts";
import { P } from "@/lib/gestao/product";

const PROFILE: FieldDef[] = [
  ["nome", "Nome"], ["site", "Site"], ["tipo", "Tipo"], ["forca", "Ponto forte", "long"], ["fraqueza", "Ponto fraco", "long"],
  ["brecha", "Brecha", "long"], ["copiar", "O que copiar", "long"],
];
const CHANNELS: FieldDef[] = [["instagram", "Instagram"], ["anuncios", "Anúncios", "long"], ["promessa", "Promessa", "long"], ["captacao", "Captação", "long"]];
const PLAN: FieldDef[] = [["nome", "Plano"], ["preco", "Preço"], ["setup", "Setup"], ["contrato", "Contrato"], ["inclui", "Inclui", "long"]];
const COMPLAINT: FieldDef[] = [["texto", "Reclamação", "long"], ["fonte", "Fonte"], ["url", "Link"]];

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

export function CompetitorsScreen() {
  return (
    <MarketPage title="Concorrentes" subtitle="Onde eles deixam brecha">
      {(market) => <Body market={market} />}
    </MarketPage>
  );
}

function Body({ market }: { market: Market }) {
  const { busy, save } = useSave();
  const [selected, setSelected] = useState<string | null>(null);
  const [name, setName] = useState("");
  const [feature, setFeature] = useState("");
  const [uploading, setUploading] = useState(false);
  const map = competitorMap(market.details ?? {});
  const competitors = list(map.concorrentes);
  const features = list(map.funcionalidades);
  const put = (patch: Obj, ok?: string) => save(() => saveCompetitors(market, { ...map, ...patch }), ok);
  const current = competitors.find((c) => str(c.nome) === selected);
  const update = (target: Obj, patch: Obj) => put({ concorrentes: competitors.map((c) => (c === target ? { ...c, ...patch } : c)) });
  const exists = (value: string) => competitors.some((c) => str(c.nome).toLowerCase() === value.toLowerCase());

  const add = async (e: React.FormEvent) => {
    e.preventDefault();
    const nome = name.trim();
    if (!nome) return;
    if (exists(nome)) return void toast.error("Esse concorrente já está cadastrado.");
    if (await put({ concorrentes: [...competitors, { nome }] })) {
      setName("");
      setSelected(nome);
    }
  };

  const next = (state: string) => {
    const keys = Object.keys(FEATURE_STATES);
    return keys[(keys.indexOf(state) + 1) % keys.length];
  };

  const players = list(marketMap(market.details ?? {}).players);

  if (current) {
    const images = list(current.images);
    const addImages = async (files: ArrayLike<File> | null) => {
      if (!files?.length) return;
      setUploading(true);
      try {
        const sent: Obj[] = [];
        for (const file of Array.from(files)) sent.push({ id: (await uploadImage(file)).split("/").pop() ?? "", legenda: "" });
        await update(current, { images: [...images, ...sent] });
      } catch (e) {
        toast.error((e as Error).message);
      }
      setUploading(false);
    };
    return (
      <>
        <div className="flex gap-2">
          <Btn variant="ghost" onClick={() => setSelected(null)}>‹ Voltar</Btn>
          <Btn variant="danger" loading={busy} onClick={async () => {
            if (!window.confirm(`Remover ${str(current.nome)}?`)) return;
            if (await put({ concorrentes: competitors.filter((c) => c !== current) }, "Concorrente removido.")) setSelected(null);
          }}>Remover</Btn>
        </div>
        <FieldsSection title={str(current.nome)} fields={PROFILE} value={current} onSave={async (v) => {
          const nome = str(v.nome);
          if (!nome || (nome.toLowerCase() !== str(current.nome).toLowerCase() && exists(nome))) {
            toast.error("Nome vazio ou já usado.");
            return false;
          }
          const ok = await update(current, v);
          if (ok) setSelected(nome);
          return ok;
        }} />
        <FieldsSection title="Canais" fields={CHANNELS} value={obj(current.canais)} onSave={(v) => update(current, { canais: v })} />
        <ListSection title="Planos e preços" fields={PLAN} items={current.planos} onSave={(v) => update(current, { planos: v })} />
        <ListSection title="Reclamações" fields={COMPLAINT} items={current.reclamacoes} onSave={(v) => update(current, { reclamacoes: v })} />
        <Section title="Prints" hint="Ctrl+V cola uma imagem da área de transferência">
          <PasteImages onPaste={addImages} />
          <input type="file" accept="image/*" multiple disabled={uploading || busy} aria-label="Enviar prints"
            onChange={(e) => { void addImages(e.target.files); e.target.value = ""; }} />
          <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            {images.map((img) => (
              <div key={str(img.id)} className="space-y-1">
                <a href={`${API_URL}/uploads/${str(img.id)}`} target="_blank" rel="noreferrer">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={`${API_URL}/uploads/${str(img.id)}`} alt={str(img.legenda) || str(current.nome)} className="h-40 w-full rounded-lg object-cover" />
                </a>
                <Btn variant="ghost" disabled={busy} onClick={() => {
                  if (window.confirm("Remover este print?")) void update(current, { images: images.filter((i) => i !== img) });
                }}>Remover</Btn>
              </div>
            ))}
          </div>
        </Section>
      </>
    );
  }

  return (
    <>
      <div className="flex flex-wrap gap-2">
        <AiButton title="Prompt dos concorrentes" allowReplace prompt={() => competitorsPrompt(`${P.name}`, competitors.map((c) => str(c.nome)))}
          onImport={async (text, replace) => {
            await saveCompetitors(market, importCompetitors(map, text, replace));
            return "Concorrentes importados.";
          }} />
        {!!players.length && (
          <Btn variant="ghost" loading={busy} onClick={() => void put(addPlayers(map, players), "Players do Mercado adicionados.")}>Puxar players do Mercado</Btn>
        )}
      </div>
      <form className="flex gap-2" onSubmit={add}>
        <input className={inputClass} placeholder="Novo concorrente" aria-label="Novo concorrente" value={name} onChange={(e) => setName(e.target.value)} />
        <Btn type="submit" loading={busy}>Adicionar</Btn>
      </form>
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {competitors.map((c) => (
          <button key={str(c.nome)} type="button" className="cursor-pointer text-left" onClick={() => setSelected(str(c.nome))}>
            <Card className="h-full space-y-1 text-sm hover:bg-muted">
              <p className="font-semibold">{str(c.nome)}</p>
              {str(c.brecha) && <p>Brecha: {str(c.brecha)}</p>}
              {str(c.fraqueza) && <p className="text-muted-foreground">Ponto fraco: {str(c.fraqueza)}</p>}
            </Card>
          </button>
        ))}
      </div>
      <Section title="Funcionalidades" hint="Clique numa célula para alternar ? → Sim → Parcial → Não">
        <form className="flex gap-2" onSubmit={async (e) => {
          e.preventDefault();
          const nome = feature.trim();
          if (!nome || features.some((f) => str(f.nome).toLowerCase() === nome.toLowerCase())) return;
          if (await put({ funcionalidades: [...features, { nome, nos: "" }] })) setFeature("");
        }}>
          <input className={inputClass} placeholder="Nova funcionalidade" aria-label="Nova funcionalidade" value={feature} onChange={(e) => setFeature(e.target.value)} />
          <Btn type="submit" loading={busy}>Adicionar</Btn>
        </form>
        {!!features.length && (
          <div className="overflow-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-xs text-muted-foreground">
                  <th className="p-2">Funcionalidade</th>
                  <th className="p-2">Nós</th>
                  {competitors.map((c) => <th key={str(c.nome)} className="p-2">{str(c.nome)}</th>)}
                  <th />
                </tr>
              </thead>
              <tbody>
                {features.map((f) => {
                  const key = str(f.nome).toLowerCase();
                  return (
                    <tr key={key} className="border-t border-border">
                      <td className="p-2">{str(f.nome)}</td>
                      <td>
                        <button type="button" disabled={busy} className="w-full cursor-pointer p-2 text-left hover:bg-muted"
                          onClick={() => void put({ funcionalidades: features.map((x) => (x === f ? { ...x, nos: next(str(x.nos)) } : x)) })}>
                          {FEATURE_STATES[str(f.nos)] ?? "?"}
                        </button>
                      </td>
                      {competitors.map((c) => {
                        const state = str(obj(c.funcionalidades)[key]);
                        return (
                          <td key={str(c.nome)}>
                            <button type="button" disabled={busy} className="w-full cursor-pointer p-2 text-left hover:bg-muted"
                              onClick={() => void update(c, { funcionalidades: { ...obj(c.funcionalidades), [key]: next(state) } })}>
                              {FEATURE_STATES[state] ?? "?"}
                            </button>
                          </td>
                        );
                      })}
                      <td>
                        <button type="button" disabled={busy} aria-label={`Remover ${str(f.nome)}`} className="cursor-pointer p-2"
                          onClick={() => { if (window.confirm(`Remover "${str(f.nome)}"?`)) void put({ funcionalidades: features.filter((x) => x !== f) }); }}>×</button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </Section>
    </>
  );
}
