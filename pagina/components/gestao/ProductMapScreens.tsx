"use client";

// Mapeamento de mercado de um produto: as mesmas telas da infraestrutura, gravando no mapa do produto.
import { MotionConfig } from "motion/react";
import { focusNiche, list, nichePersonas, saveDetails, str, type Obj } from "@/lib/gestao/mapping";
import type { Market } from "@/lib/gestao/business";
import { CompetitorsRoom } from "./CompetitorsScreen";
import { ProductMarketPage } from "./map-scope";
import { MarketRoom } from "./market/MarketRoom";
import { Arena } from "./niches/Arena";
import { Dossier } from "./niches/Dossier";
import { PainsRoom } from "./pains/PainsRoom";
import { PersonaRoom } from "./personas/PersonaRoom";

export function ProductMarketScreen() {
  return (
    <ProductMarketPage title="Mercado" subtitle="Onde atacar, quanto vale e por quê">
      {(market) => <MarketRoom market={market} />}
    </ProductMarketPage>
  );
}

export function ProductNichesScreen() {
  return (
    <ProductMarketPage title="Nichos" subtitle="Onde concentrar a energia">
      {(market) => <Arena market={market} />}
    </ProductMarketPage>
  );
}

export function ProductNicheScreen({ id }: { id: string }) {
  return (
    <ProductMarketPage title="Nicho" subtitle="Ficha completa do nicho">
      {(market) => <Dossier market={market} id={id} />}
    </ProductMarketPage>
  );
}

export function ProductPainsScreen() {
  return (
    <ProductMarketPage title="Dores" subtitle="Do nicho em foco">
      {(market) => <PainsRoom market={market} />}
    </ProductMarketPage>
  );
}

export function ProductPersonasScreen() {
  return (
    <ProductMarketPage title="Personas" subtitle="Quem compra">
      {(market) => <Personas market={market} />}
    </ProductMarketPage>
  );
}

function Personas({ market }: { market: Market }) {
  const all = list(market.details?.personas_json);
  const put = (rows: Obj[]) => saveDetails(market, { personas_json: JSON.stringify(rows) });
  return (
    <PersonaRoom market={market} all={all} canEdit ready
      persist={(v) => {
        const id = str(v.id);
        return put(id ? all.map((p) => (str(p.id) === id ? { ...p, ...v } : p)) : [...all, { ...v, id: `persona_${Date.now()}` }]);
      }}
      destroy={(id) => put(all.filter((p) => str(p.id) !== str(id)))}
      shell={(_, actions, body) => <>{actions}{body}</>} />
  );
}

export function ProductCompetitorsScreen() {
  return (
    <ProductMarketPage title="Concorrentes" subtitle="Onde eles deixam brecha">
      {(market) => (
        <MotionConfig reducedMotion="user">
          <CompetitorsRoom market={market} persona={nichePersonas(list(market.details?.personas_json), "", focusNiche(market))[0]} />
        </MotionConfig>
      )}
    </ProductMarketPage>
  );
}
