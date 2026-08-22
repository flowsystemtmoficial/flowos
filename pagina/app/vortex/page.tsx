import type { Metadata } from "next";
import VortexClientPage from "./VortexClientPage";

export const metadata: Metadata = {
  title: "Vortex Lab — Academia de Musculação e Artes Marciais",
  description:
    "Musculação de alta performance, Muay Thai e Jiu-Jitsu em um só lugar. Estrutura de elite, professores faixa-preta e acesso 24/7.",
  openGraph: {
    title: "Vortex Lab — Academia de Musculação e Artes Marciais",
    description:
      "Musculação de alta performance, Muay Thai e Jiu-Jitsu em um só lugar. Estrutura de elite, professores faixa-preta e acesso 24/7.",
    type: "website",
  },
  twitter: {
    card: "summary_large_image",
  },
};

export default function VortexPage() {
  return <VortexClientPage />;
}
