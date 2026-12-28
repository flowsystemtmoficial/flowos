"use client";

// Dores do nicho em foco. Personas ficam em ./personas.
import { MarketPage } from "./mapping-parts";
import { PainsRoom } from "./pains/PainsRoom";

export function PainsScreen() {
  return (
    <MarketPage title="Dores" subtitle="Do nicho em foco">
      {(market) => <PainsRoom market={market} />}
    </MarketPage>
  );
}
