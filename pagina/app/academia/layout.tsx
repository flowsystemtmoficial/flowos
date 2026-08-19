import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "FORJE SUA DISCIPLINA | CT Artes Marciais",
  description: "Centro de Treinamento de Artes Marciais Premium. Treine Muay Thai, Jiu-Jitsu, Boxe e MMA com mestres campeões. Agende sua aula experimental gratuita agora.",
};

export default function AcademiaLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <>{children}</>;
}
