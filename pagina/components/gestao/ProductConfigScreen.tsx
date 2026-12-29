"use client";

// Configuração do produto: cadastro, ficha e o que o produto sabe da Empresa.
import { Plus, Trash2 } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { Btn, Card, Field, inputClass } from "@/components/imobgrowth/app/ui";
import type { Market } from "@/lib/gestao/business";
import { str } from "@/lib/gestao/mapping";
import { usePositioning } from "@/lib/gestao/positioning";
import { SHEET_FIELDS, companyContext, companyData, productsOf, removeProduct, saveProducts, type Product } from "@/lib/gestao/prompts/product-map";
import { ProductPicker, useSelectedProduct } from "./map-scope";
import { MarketPage, useSave } from "./mapping-parts";

export function ProductConfigScreen() {
  return (
    <MarketPage title="Configuração do produto" subtitle="Os produtos e o que a IA sabe sobre cada um">
      {(market) => <Body market={market} />}
    </MarketPage>
  );
}

function Body({ market }: { market: Market }) {
  const { busy, save } = useSave();
  const products = productsOf(market);
  const { product, select } = useSelectedProduct(products);
  const [adding, setAdding] = useState(false);
  const [name, setName] = useState("");

  const add = async (e: React.FormEvent) => {
    e.preventDefault();
    const nome = name.trim();
    if (!nome) return;
    if (products.some((p) => p.nome.toLowerCase() === nome.toLowerCase())) return void toast.error("Esse produto já está cadastrado.");
    const id = `prod_${Date.now()}`;
    if (await save(() => saveProducts(market, [...products, { id, nome }]), "Produto criado.")) {
      select(id);
      setName("");
      setAdding(false);
    }
  };

  return (
    <>
      <ProductPicker products={products} current={product?.id ?? ""} onSelect={select}>
        {adding || !product ? (
          <form className="flex min-w-64 flex-1 gap-2" onSubmit={add}>
            <input className={inputClass} autoFocus placeholder="Nome do novo produto" aria-label="Nome do novo produto" value={name}
              onChange={(e) => setName(e.target.value)} onKeyDown={(e) => e.key === "Escape" && setAdding(false)} />
            <Btn type="submit" loading={busy}>Adicionar</Btn>
          </form>
        ) : (
          <button type="button" onClick={() => setAdding(true)}
            className="inline-flex cursor-pointer items-center gap-1.5 rounded-full border border-dashed border-border px-4 py-2 text-sm text-muted-foreground hover:border-primary hover:text-primary">
            <Plus className="size-4" />Novo produto
          </button>
        )}
      </ProductPicker>
      {product && <Sheet key={product.id} market={market} products={products} product={product} />}
    </>
  );
}

function Sheet({ market, products, product }: { market: Market; products: Product[]; product: Product }) {
  const { busy, save } = useSave();
  // Só o que foi mexido: o resto acompanha o que está salvo.
  const [draft, setDraft] = useState<Record<string, string>>({});
  const value = (key: string) => draft[key] ?? str(product[key]);
  const next: Product = { ...product, ...draft, nome: draft.nome?.trim() || product.nome };
  const changed = Object.keys(draft).some((k) => draft[k].trim() !== str(product[k]));

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (products.some((p) => p.id !== product.id && p.nome.toLowerCase() === next.nome.toLowerCase())) {
      return void toast.error("Já existe um produto com esse nome.");
    }
    const saved = { ...next, ...Object.fromEntries(Object.keys(draft).map((k) => [k, str(next[k])])) };
    if (await save(() => saveProducts(market, products.map((p) => (p.id === product.id ? saved : p))))) setDraft({});
  };

  return (
    <div className="grid items-start gap-4 xl:grid-cols-2">
      <Card>
        <form className="space-y-3" onSubmit={submit}>
          <h2 className="font-bold">Ficha</h2>
          {SHEET_FIELDS.map(([key, label, kind]) => (
            <Field key={key} label={label}>
              {kind === "long" ? (
                <textarea className={inputClass} rows={3} value={value(key)} onChange={(e) => setDraft({ ...draft, [key]: e.target.value })} />
              ) : (
                <input className={inputClass} value={value(key)} onChange={(e) => setDraft({ ...draft, [key]: e.target.value })} />
              )}
            </Field>
          ))}
          <div className="flex flex-wrap items-center gap-2">
            <Btn type="submit" loading={busy} disabled={!changed}>Salvar</Btn>
            <button type="button" disabled={busy}
              className="ml-auto inline-flex cursor-pointer items-center gap-1.5 rounded-lg px-3 py-2 text-sm text-muted-foreground hover:bg-red-500/10 hover:text-red-500 disabled:opacity-60"
              onClick={() => {
                if (window.confirm(`Excluir o produto "${product.nome}" com o mapeamento de mercado, a oferta, a marca e os manuais dele?`)) {
                  void save(() => removeProduct(market, product.id), "Produto excluído.");
                }
              }}>
              <Trash2 className="size-4" />Excluir produto
            </button>
          </div>
        </form>
      </Card>
      <Knowledge market={market} product={next} />
    </div>
  );
}

/** O que os prompts do produto recebem: a ficha dele e a Empresa, igual para todos os produtos. */
function Knowledge({ market, product }: { market: Market; product: Product }) {
  const { q, infraId } = usePositioning();
  const { niches, personas, competitors } = companyData(market, q.data?.personas, infraId);
  return (
    <Card className="space-y-3">
      <div>
        <h2 className="font-bold">O que o produto sabe</h2>
        <p className="text-xs text-muted-foreground">A ficha e a seção Empresa abrem todos os prompts do produto, sem nicho em foco.</p>
      </div>
      <p className="text-sm font-semibold">Mercado · {niches.length} nichos com as dores · {personas.length} personas · {competitors.length} concorrentes</p>
      <pre className="max-h-96 overflow-auto whitespace-pre-wrap break-words rounded-lg border border-border bg-muted/40 p-3 font-mono text-xs leading-relaxed">{companyContext(market, q.data?.personas, infraId, product)}</pre>
    </Card>
  );
}
