"use client";

// Mapeamento de produto: um mapa por produto, com seis blocos.
import { useState } from "react";
import { toast } from "sonner";
import { toMarkdown } from "@/lib/gestao/ai";
import type { Market } from "@/lib/gestao/business";
import { list, str, type Obj } from "@/lib/gestao/mapping";
import {
  FEATURE_FIELDS, GAP_FIELDS, PLAYER_FIELDS, REQUIREMENT_FIELDS, SHEET_FIELDS, STEP_FIELDS,
  fromCompetitors, importProduct, productPrompt, productsOf, saveProducts, type Product,
} from "@/lib/gestao/prompts/product-map";
import { Btn, Card, inputClass } from "@/components/imobgrowth/app/ui";
import { AiButton, ExportButton } from "./AiTools";
import { FieldsSection, ListSection, MarketPage, Section, useSave } from "./mapping-parts";

export function ProductScreen() {
  return (
    <MarketPage title="Produto" subtitle="O que ele é, o que precisa ter e onde há espaço">
      {(market) => <Body market={market} />}
    </MarketPage>
  );
}

function Body({ market }: { market: Market }) {
  const { busy, save } = useSave();
  const products = productsOf(market);
  const [selected, setSelected] = useState("");
  const [name, setName] = useState("");
  const product = products.find((p) => p.id === selected) ?? products[0];

  const add = async (nome: string) => {
    if (!nome) return;
    if (products.some((p) => p.nome.toLowerCase() === nome.toLowerCase())) return void toast.error("Esse produto já está cadastrado.");
    const id = `prod_${Date.now()}`;
    if (await save(() => saveProducts(market, [...products, { id, nome }]), "Produto criado.")) {
      setSelected(id);
      setName("");
    }
  };

  return (
    <>
      <div className="flex flex-wrap items-center gap-2">
        {products.map((p) => (
          <Btn key={p.id} variant={p.id === product?.id ? undefined : "ghost"} onClick={() => setSelected(p.id)}>{p.nome}</Btn>
        ))}
        <form className="flex min-w-64 flex-1 gap-2" onSubmit={(e) => { e.preventDefault(); void add(name.trim()); }}>
          <input className={inputClass} placeholder="Novo produto" aria-label="Novo produto" value={name} onChange={(e) => setName(e.target.value)} />
          <Btn type="submit" loading={busy}>Adicionar</Btn>
        </form>
      </div>
      {product ? (
        <Details key={product.id} market={market} products={products} product={product} />
      ) : (
        <Card className="space-y-3">
          <p className="text-sm text-muted-foreground">Nenhum produto mapeado ainda.</p>
          <Btn loading={busy} onClick={() => void add("PDV de vendas")}>Começar pelo PDV de vendas</Btn>
        </Card>
      )}
    </>
  );
}

function Details({ market, products, product }: { market: Market; products: Product[]; product: Product }) {
  const { busy, save } = useSave();
  const put = (next: Product, ok?: string) => save(() => saveProducts(market, products.map((p) => (p.id === next.id ? next : p))), ok);
  const patch = (key: string) => (rows: Obj[]) => put({ ...product, [key]: rows });
  const essentials = list(product.funcionalidades).filter((f) => f.prioridade === "essencial");
  const missing = essentials.filter((f) => f.situacao !== "sim");
  const sources = list(product.fontes);
  const { id: _id, ...content } = product;

  return (
    <>
      <div className="flex flex-wrap gap-2">
        <AiButton title={`Mapeamento de ${product.nome}`} allowReplace prompt={() => productPrompt(market, product)}
          onImport={async (text, replace) => {
            const next = importProduct(product, text, replace);
            await saveProducts(market, products.map((p) => (p.id === next.id ? next : p)));
            return "Produto mapeado.";
          }} />
        <Btn variant="ghost" loading={busy} onClick={() => void put(fromCompetitors(market, product), "Dados dos Concorrentes adicionados.")}>
          Puxar dos Concorrentes
        </Btn>
        <ExportButton title={`Produto · ${product.nome}`} name={`produto_${product.nome}`} body={toMarkdown(content)} json={content} />
        <Btn variant="danger" disabled={busy} onClick={() => {
          if (window.confirm(`Excluir o produto "${product.nome}" e todo o mapeamento dele?`)) {
            void save(() => saveProducts(market, products.filter((p) => p.id !== product.id)), "Produto excluído.");
          }
        }}>Excluir produto</Btn>
      </div>

      <FieldsSection title="Ficha" hint="O que é, para quem e que problema resolve" fields={SHEET_FIELDS} value={product}
        onSave={(v) => put({ ...product, ...v, nome: str(v.nome) || product.nome })} />
      <ListSection title="Como funciona" hint="O fluxo de uso, passo a passo" fields={STEP_FIELDS} items={product.como_funciona} onSave={patch("como_funciona")} />
      <ListSection title="Funcionalidades" hint={essentials.length ? `${essentials.length - missing.length} de ${essentials.length} essenciais prontas` : "Obrigatório, diferencial e o que pode esperar"}
        fields={FEATURE_FIELDS} items={product.funcionalidades} onSave={patch("funcionalidades")} />
      <ListSection title="Requisitos" hint="Integrações, equipamentos e obrigações legais" fields={REQUIREMENT_FIELDS} items={product.requisitos} onSave={patch("requisitos")} />
      <ListSection title="No mercado" hint="Quem vende, por quanto e do que os clientes reclamam" fields={PLAYER_FIELDS} items={product.mercado} onSave={patch("mercado")} />

      {!!missing.length && (
        <Section title="Essenciais que faltam" hint="Calculado das funcionalidades marcadas como essenciais e ainda não prontas">
          <ul className="list-disc space-y-1 pl-5 text-sm">
            {missing.map((f, i) => <li key={i}>{str(f.nome)}{f.situacao === "parcial" ? " (parcial)" : ""}</li>)}
          </ul>
        </Section>
      )}
      <ListSection title="Lacunas" hint="O que falta no nosso e o que ninguém resolve bem" fields={GAP_FIELDS} items={product.lacunas} onSave={patch("lacunas")} />

      {!!sources.length && (
        <Section title="Fontes">
          <ul className="space-y-1 text-sm">
            {sources.map((s, i) => (
              <li key={i}>
                {/^https?:\/\//.test(str(s.url))
                  ? <a className="underline" href={str(s.url)} target="_blank" rel="noopener noreferrer">{str(s.titulo) || str(s.url)}</a>
                  : str(s.titulo)}
                {str(s.ano) && ` (${str(s.ano)})`}
              </li>
            ))}
          </ul>
        </Section>
      )}
    </>
  );
}
