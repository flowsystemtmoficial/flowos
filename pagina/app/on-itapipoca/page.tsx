import type { Metadata } from "next";
import OnItapipocaClientPage from "./OnItapipocaClientPage";

export const metadata: Metadata = {
  title: "OPEM Itapipoca 2026 — Campeonato de Jiu-Jitsu",
  description:
    "Dois dias. Doze tatames. Uma única pergunta: quem aguenta o ritmo até o último minuto do absoluto? Garanta sua vaga no OPEM Itapipoca 2026.",
  openGraph: {
    title: "OPEM Itapipoca 2026 — Campeonato de Jiu-Jitsu",
    description:
      "Dois dias. Doze tatames. Uma única pergunta: quem aguenta o ritmo até o último minuto do absoluto? Garanta sua vaga no OPEM Itapipoca 2026.",
    type: "website",
  },
  twitter: {
    card: "summary_large_image",
  },
};

export default function OnItapipocaPage() {
  return <OnItapipocaClientPage />;
}
