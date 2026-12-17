import type { Metadata } from "next";
import OnItapipocaClientPage from "./OnItapipocaClientPage";
import { eventoMetaDescription } from "./data/event";

export const metadata: Metadata = {
  title: "OPEN ITAPIPOCA 2026 — Campeonato de Jiu-Jitsu",
  description: eventoMetaDescription,
  openGraph: {
    title: "OPEN ITAPIPOCA 2026 — Campeonato de Jiu-Jitsu",
    description: eventoMetaDescription,
    type: "website",
  },
  twitter: {
    card: "summary_large_image",
  },
};

export default function OnItapipocaPage() {
  return <OnItapipocaClientPage />;
}
