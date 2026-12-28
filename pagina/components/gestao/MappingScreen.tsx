"use client";

// Mapeamento: visão geral e mercado.
import { MarketPage } from "./mapping-parts";
import { MarketRoom } from "./market/MarketRoom";
import { OverviewRoom } from "./overview/OverviewRoom";

export function MappingScreen() {
  return (
    <MarketPage title="Mapeamento" subtitle="Visão estratégica do mercado">
      {(market) => <OverviewRoom market={market} />}
    </MarketPage>
  );
}

export function MarketScreen() {
  return (
    <MarketPage title="Mercado" subtitle="Onde atacar, quanto vale e por quê">
      {(market) => <MarketRoom market={market} />}
    </MarketPage>
  );
}
