import type { Metadata } from "next";
import ForjaClientPage from "./ForjaClientPage";

export const metadata: Metadata = {
  title: "Academia Forja — Musculação, Cross, Boxe e Cycle em São Paulo",
  description:
    "Academia Forja: 2.400 m² de estrutura, treino periodizado e time técnico dedicado. Agende sua aula experimental gratuita.",
  openGraph: {
    title: "Academia Forja — Musculação, Cross, Boxe e Cycle em São Paulo",
    description:
      "Academia Forja: 2.400 m² de estrutura, treino periodizado e time técnico dedicado. Agende sua aula experimental gratuita.",
    type: "website",
  },
  twitter: {
    card: "summary_large_image",
  },
};

export default function ForjaPage() {
  return <ForjaClientPage />;
}
