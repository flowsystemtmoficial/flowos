"use client";

// Mapeamento de quem: da infraestrutura (padrão) ou de um produto. Muda os links dos nichos e o que o prompt diz à IA.
import Link from "next/link";
import { createContext, useContext, useState, type ReactNode } from "react";
import type { Market } from "@/lib/gestao/business";
import { productMarket, str, type Obj } from "@/lib/gestao/mapping";
import { productsOf, type Product } from "@/lib/gestao/prompts/product-map";
import { cn } from "@/lib/utils";
import { MarketPage } from "./mapping-parts";

const Scope = createContext({ base: "/gestao", brief: "" });
export const useMapScope = () => useContext(Scope);

export function useNicheHref() {
  const { base } = useMapScope();
  return (n: { id: string }, act?: string) => `${base}/nichos/${encodeURIComponent(n.id)}${act ? `#${act}` : ""}`;
}

/** O produto escolhido vale para todas as telas do produto. */
const SELECTED_KEY = "gestao_produto";

export function useSelectedProduct(products: Product[]) {
  const [selected, setSelected] = useState(() => window.localStorage.getItem(SELECTED_KEY) ?? "");
  const select = (id: string) => {
    window.localStorage.setItem(SELECTED_KEY, id);
    setSelected(id);
  };
  return { product: products.find((p) => p.id === selected) ?? products[0], select };
}

export function ProductPicker({ products, current, onSelect, render = (p) => p.nome, children }: {
  products: Product[]; current: string; onSelect: (id: string) => void;
  render?: (product: Product) => ReactNode; children?: ReactNode;
}) {
  return (
    <nav aria-label="Produtos" className="flex flex-wrap items-center gap-2">
      {products.map((p) => {
        const active = p.id === current;
        return (
          <button key={p.id} type="button" aria-current={active ? "page" : undefined} onClick={() => onSelect(p.id)}
            className={cn("inline-flex cursor-pointer items-center gap-2 rounded-full border px-4 py-2 text-sm font-semibold transition-colors",
              active ? "border-primary bg-primary/15" : "border-border hover:bg-muted")}>
            {render(p)}
          </button>
        );
      })}
      {children}
    </nav>
  );
}

/** Sem isto a IA responderia sobre o mercado da infraestrutura, e não sobre o do produto. */
function briefOf(product: Obj) {
  const rows = ([["Nome", "nome"], ["Categoria", "categoria"], ["O que é", "resumo"], ["Para quem", "para_quem"]] as const)
    .flatMap(([label, key]) => (str(product[key]) ? [`- ${label}: ${str(product[key])}`] : []));
  return `PRODUTO EM FOCO
${rows.join("\n")}

Todo o pedido abaixo é sobre o mercado DESTE produto. Onde o texto falar do mercado ou do setor em geral, leia como o mercado dessa categoria de produto; concorrentes são quem vende essa categoria; nichos, dores e personas são de quem compraria este produto.

---

`;
}

type Body = (market: Market, product: Product) => ReactNode;

export function ProductMarketPage({ title, subtitle, children }: { title: string; subtitle?: string; children: Body }) {
  return (
    <MarketPage title={title} subtitle={subtitle}>
      {(market) => <Scoped market={market}>{children}</Scoped>}
    </MarketPage>
  );
}

function Scoped({ market, children }: { market: Market; children: Body }) {
  const products = productsOf(market);
  const { product, select } = useSelectedProduct(products);
  if (!product) {
    return (
      <p className="text-sm text-muted-foreground">
        Nenhum produto cadastrado. <Link href="/gestao/produto" className="underline">Criar o primeiro em Produto</Link>
      </p>
    );
  }
  return (
    <Scope.Provider value={{ base: "/gestao/produto", brief: briefOf(product) }}>
      <ProductPicker products={products} current={product.id} onSelect={select} />
      <div key={product.id} className="contents">{children(productMarket(market, product.id), product)}</div>
    </Scope.Provider>
  );
}
