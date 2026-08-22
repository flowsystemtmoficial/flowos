import type { Metadata } from "next";
import HonraClientPage from "./HonraClientPage";

export const metadata: Metadata = {
  title: "Honra CT — Centro de Treinamento de Artes Marciais",
  description:
    "Treine Jiu-Jitsu, Muay Thai, Boxe e MMA na melhor estrutura de artes marciais. Agende uma aula experimental gratuita.",
  openGraph: {
    title: "Honra CT — Centro de Treinamento de Artes Marciais",
    description:
      "Treine Jiu-Jitsu, Muay Thai, Boxe e MMA na melhor estrutura de artes marciais. Agende uma aula experimental gratuita.",
    type: "website",
  },
  twitter: {
    card: "summary_large_image",
  },
};

export default function HonraPage() {
  return <HonraClientPage />;
}
