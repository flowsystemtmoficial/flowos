"use client";

// Dores: a visão geral por nicho e o detalhe de um nicho. Personas ficam em ./personas.
import { MarketPage } from "./mapping-parts";
import { PainsBoard } from "./pains/PainsBoard";
import { PainsRoom } from "./pains/PainsRoom";

export function PainsScreen() {
  return (
    <MarketPage title="Dores" subtitle="De cada nicho mapeado">
      {(market) => <PainsBoard market={market} />}
    </MarketPage>
  );
}

export function PainScreen({ id }: { id: string }) {
  return (
    <MarketPage title="Dores" subtitle="Do nicho">
      {(market) => <PainsRoom market={market} id={id} />}
    </MarketPage>
  );
}
