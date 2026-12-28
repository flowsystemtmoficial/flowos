"use client";

// Oferta completa do produto, uma tela por pilar (produto, oferta, marca, manuais) e por frente do mapeamento.
import { Plus, Trash2 } from "lucide-react";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { toast } from "sonner";
import { toMarkdown } from "@/lib/gestao/ai";
import type { Market } from "@/lib/gestao/business";
import { allNiches, list, obj, productMapOf, productMarket, saveDetails, str, type Obj } from "@/lib/gestao/mapping";
import { BLOCKS, pillarScores, plays, readinessColor, type ListKey, type Pillar, type Target, type View } from "@/lib/gestao/product-insights";
import { usePositioning } from "@/lib/gestao/positioning";
import {
  SHEET_FIELDS, fromCompetitors, importProduct, productPrompt, productsOf, saveProducts, type Product,
} from "@/lib/gestao/prompts/product-map";
import { Btn, Card, inputClass } from "@/components/imobgrowth/app/ui";
import { AiButton, ExportButton } from "./AiTools";
import { ProductPicker, useSelectedProduct } from "./map-scope";
import { FieldsModal, MarketPage, useSave } from "./mapping-parts";
import { Arsenal } from "./product-room/Arsenal";
import { Battlefield } from "./product-room/Battlefield";
import { Gaps } from "./product-room/Gaps";
import { Hero, Plays } from "./product-room/Hero";
import { Journey } from "./product-room/Journey";
import { PILLAR_ROUTES, Pillars } from "./product-room/Pillars";
import { BrandTab, ManualsTab, OfferTab } from "./product-room/tabs";

const PAGES: Record<Pillar, { title: string; subtitle: string }> = {
  produto: { title: "Produto", subtitle: "Estamos prontos para vender, o que construir agora e onde atacar" },
  oferta: { title: "Oferta", subtitle: "O que o cliente vê e por que é difícil dizer não" },
  marca: { title: "Marca", subtitle: "Quem o produto é e como fala" },
  manuais: { title: "Manuais", subtitle: "Vender, implantar, sustentar e proteger" },
};

const VIEWS: Record<View, { title: string; subtitle: string }> = {
  arsenal: { title: "Arsenal", subtitle: "O que o produto faz e o que ainda falta construir" },
  jornada: { title: "Jornada", subtitle: "Como o cliente usa e o que o produto precisa cumprir" },
  batalha: { title: "Campo de batalha", subtitle: "Quem vende o mesmo, por quanto e onde falha" },
  ataque: { title: "Onde atacar", subtitle: "As brechas que ninguém resolve bem" },
};

/** Personas não arquivadas da infra ou ligadas a um nicho deste mercado. */
function marketPersonas(market: Market, personas: Obj[] | undefined, infraId: string) {
  const niches = new Set(allNiches(market).map((n) => n.id));
  return (personas ?? []).filter((p) => p.status !== "arquivada" && (str(p.infrastructure_id) === infraId || niches.has(str(p.niche_id))));
}

export function ProductScreen({ pillar = "produto", view }: { pillar?: Pillar; view?: View }) {
  return (
    <MarketPage {...(view ? VIEWS[view] : PAGES[pillar])}>
      {(market) => <Body market={market} pillar={pillar} view={view} />}
    </MarketPage>
  );
}

function Body({ market, pillar, view }: { market: Market; pillar: Pillar; view?: View }) {
  const { busy, save } = useSave();
  const products = productsOf(market);
  const { product, select } = useSelectedProduct(products);
  const [adding, setAdding] = useState(false);
  const [name, setName] = useState("");

  const add = async (nome: string) => {
    if (!nome) return;
    if (products.some((p) => p.nome.toLowerCase() === nome.toLowerCase())) return void toast.error("Esse produto já está cadastrado.");
    const id = `prod_${Date.now()}`;
    if (await save(() => saveProducts(market, [...products, { id, nome }]), "Produto criado.")) {
      select(id);
      setName("");
      setAdding(false);
    }
  };

  if (!product) {
    return (
      <Card className="relative overflow-hidden p-10 text-center">
        <div aria-hidden className="pointer-events-none absolute -top-32 left-1/2 size-96 -translate-x-1/2 rounded-full bg-primary/20 blur-3xl" />
        <div className="relative space-y-3">
          <p className="text-2xl font-black tracking-tight">Nenhum produto no mapa ainda.</p>
          <p className="text-sm text-muted-foreground">Mapeie o primeiro para saber se ele está pronto para vender.</p>
          <Btn loading={busy} onClick={() => void add("PDV de vendas")}>Começar pelo PDV de vendas</Btn>
        </div>
      </Card>
    );
  }

  return (
    <>
      <ProductPicker products={products} current={product.id} onSelect={select} render={(p) => {
        const ready = pillarScores(p)[pillar];
        return (
          <>
            <span aria-hidden className="size-2 rounded-full" style={{ backgroundColor: readinessColor(ready) }} />
            {p.nome}
            <span className="text-xs tabular-nums text-muted-foreground">{ready === null ? "—" : `${ready}%`}</span>
          </>
        );
      }}>
        {pillar === "produto" && !view && (adding ? (
          <form className="flex min-w-64 flex-1 gap-2" onSubmit={(e) => { e.preventDefault(); void add(name.trim()); }}>
            <input className={inputClass} autoFocus placeholder="Nome do novo produto" aria-label="Nome do novo produto" value={name}
              onChange={(e) => setName(e.target.value)} onKeyDown={(e) => e.key === "Escape" && setAdding(false)} />
            <Btn type="submit" loading={busy}>Adicionar</Btn>
          </form>
        ) : (
          <button type="button" onClick={() => setAdding(true)}
            className="inline-flex cursor-pointer items-center gap-1.5 rounded-full border border-dashed border-border px-4 py-2 text-sm text-muted-foreground hover:border-primary hover:text-primary">
            <Plus className="size-4" />Novo produto
          </button>
        ))}
      </ProductPicker>
      <Room key={product.id} market={market} products={products} product={product} pillar={pillar} view={view} />
    </>
  );
}

type RoomProps = { market: Market; products: Product[]; product: Product; pillar: Pillar; view?: View };

function Room({ market, products, product, pillar, view }: RoomProps) {
  const router = useRouter();
  const { busy, save } = useSave();
  const positioning = usePositioning();
  const [editing, setEditing] = useState<Target | null>(null);
  const [sheet, setSheet] = useState(false);
  // Enquanto o mapa do produto está vazio, vale o da infraestrutura.
  const mapped = Object.keys(productMapOf(market, product.id)).length > 0;
  const source = mapped ? productMarket(market, product.id) : market;
  const personas = () => mapped
    ? list(source.details?.personas_json).filter((p) => p.status !== "arquivada")
    : marketPersonas(market, positioning.q.data?.personas, positioning.infraId);
  const removeProduct = () => {
    const { [product.id]: _map, ...maps } = obj(market.details?.product_maps_json);
    return saveDetails(market, {
      products_json: JSON.stringify(products.filter((p) => p.id !== product.id)), product_maps_json: JSON.stringify(maps),
    });
  };

  const put = (next: Product, ok?: string) => save(() => saveProducts(market, products.map((p) => (p.id === next.id ? next : p))), ok);
  const rows = (key: ListKey) => list(product[key]);
  const putRows = (key: ListKey, next: Obj[]) => put({ ...product, [key]: next });
  const onOpen = (key: ListKey, index: number, preset?: Obj) => setEditing({ key, index, preset });
  const onPatch = (key: ListKey, index: number, patch: Obj) =>
    void putRows(key, rows(key).map((r, i) => (i === index ? { ...r, ...patch } : r)));
  const tab = { market, product, positioning, onSave: (next: Product) => saveProducts(market, products.map((p) => (p.id === next.id ? next : p))) };

  const sources = list(product.fontes);
  const { id: _id, ...content } = product;
  const current = editing && rows(editing.key);

  if (pillar === "oferta") return <OfferTab {...tab} />;
  if (pillar === "marca") return <BrandTab {...tab} />;
  if (pillar === "manuais") return <ManualsTab {...tab} />;

  return (
    <>
      {!view && (
        <>
          <div className="flex flex-wrap items-center gap-2">
            <AiButton title={`Oferta completa de ${product.nome}`} label="Prompt IA: oferta completa" allowReplace prompt={() => productPrompt(source, product, personas())}
              onImport={async (text, replace) => {
                const next = importProduct(product, text, replace);
                await saveProducts(market, products.map((p) => (p.id === next.id ? next : p)));
                return "Produto importado.";
              }} />
            <Btn variant="ghost" loading={busy} onClick={() => void put(fromCompetitors(source, product), "Dados dos Concorrentes adicionados.")}>
              Puxar dos Concorrentes
            </Btn>
            <ExportButton title={`Produto · ${product.nome}`} name={`produto_${product.nome}`} body={toMarkdown(content)} json={content} />
            <button type="button" disabled={busy} aria-label="Excluir produto" title="Excluir produto"
              className="ml-auto cursor-pointer rounded-lg p-2 text-muted-foreground hover:bg-red-500/10 hover:text-red-500 disabled:opacity-60"
              onClick={() => {
                if (window.confirm(`Excluir o produto "${product.nome}" com o mapeamento de mercado, a oferta, a marca e os manuais dele?`)) {
                  void save(removeProduct, "Produto excluído.");
                }
              }}>
              <Trash2 className="size-4" />
            </button>
          </div>

          <Hero product={product} onSheet={() => setSheet(true)} />
          <Pillars scores={pillarScores(product)} />
          <Plays plays={plays(product)} onPlay={(play) => {
            if (play.pillar !== "produto") router.push(PILLAR_ROUTES[play.pillar]);
            else if (play.target) setEditing(play.target);
          }} />

          {sources.length > 0 && (
            <details className="rounded-2xl border border-border bg-card p-4 text-sm">
              <summary className="cursor-pointer font-bold">Fontes · {sources.length}</summary>
              <ul className="mt-2 space-y-1">
                {sources.map((s, i) => (
                  <li key={i}>
                    {/^https?:\/\//.test(str(s.url))
                      ? <a className="underline" href={str(s.url)} target="_blank" rel="noopener noreferrer">{str(s.titulo) || str(s.url)}</a>
                      : str(s.titulo)}
                    {str(s.ano) && ` (${str(s.ano)})`}
                  </li>
                ))}
              </ul>
            </details>
          )}
        </>
      )}

      {view === "arsenal" && <Arsenal rows={rows("funcionalidades")} onOpen={onOpen} onPatch={onPatch} busy={busy} />}
      {view === "jornada" && <Journey steps={rows("como_funciona")} requirements={rows("requisitos")} onOpen={onOpen} onPatch={onPatch} busy={busy} />}
      {view === "batalha" && <Battlefield rows={rows("mercado")} ourPrice={product.preco} onOpen={onOpen} />}
      {view === "ataque" && <Gaps rows={rows("lacunas")} onOpen={onOpen} />}

      {sheet && (
        <FieldsModal title="Ficha" fields={SHEET_FIELDS} value={product} onClose={() => setSheet(false)}
          onSave={(v) => put({ ...product, ...v, nome: str(v.nome) || product.nome })} />
      )}
      {editing && current && (
        <FieldsModal title={BLOCKS[editing.key].title} fields={BLOCKS[editing.key].fields} onClose={() => setEditing(null)}
          value={current[editing.index] ?? editing.preset ?? {}}
          onSave={(v) => putRows(editing.key, editing.index < current.length ? current.map((r, i) => (i === editing.index ? v : r)) : [...current, v])}
          onDelete={editing.index < current.length ? () => putRows(editing.key, current.filter((_, i) => i !== editing.index)) : undefined} />
      )}
    </>
  );
}
