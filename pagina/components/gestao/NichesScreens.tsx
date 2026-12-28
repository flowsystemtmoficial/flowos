"use client";

// Nichos: a arena (lista) e o dossiê (ficha) do nicho.
import { MarketPage } from "./mapping-parts";
import { Arena } from "./niches/Arena";
import { Dossier } from "./niches/Dossier";

export function NichesScreen() {
  return (
    <MarketPage title="Nichos" subtitle="Onde concentrar a energia">
      {(market) => <Arena market={market} />}
    </MarketPage>
  );
}

export function NicheScreen({ id }: { id: string }) {
  return (
    <MarketPage title="Nicho" subtitle="Ficha completa do nicho">
      {(market) => <Dossier market={market} id={id} />}
    </MarketPage>
  );
}
