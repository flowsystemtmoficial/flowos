import type { Metadata } from "next";

import "./gabrielsantos.css";
import { GabrielsantosHub } from "./components/GabrielsantosHub";
import { DEFAULT_HUB_PRODUCTS, DEFAULT_HUB_PROFILE } from "./data";

export const metadata: Metadata = {
  title: "Gabriel Santos — Desenvolvedor Full Stack",
  description: DEFAULT_HUB_PROFILE.bio,
};

export default function GabrielsantosPage() {
  return (
    <div className="hub-template-gabrielsantos">
      <GabrielsantosHub
        profile={DEFAULT_HUB_PROFILE}
        products={DEFAULT_HUB_PRODUCTS}
      />
    </div>
  );
}
