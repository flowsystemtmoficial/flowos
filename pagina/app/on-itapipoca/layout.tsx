import type { Metadata } from "next";

export const metadata: Metadata = {
  title: {
    default: "OPEN ITAPIPOCA 2026 — Campeonato de Jiu-Jitsu",
    template: "%s | OPEN ITAPIPOCA 2026",
  },
  description:
    "Dois dias. Doze tatames. Uma única pergunta: quem aguenta o ritmo até o último minuto do absoluto? Garanta sua vaga no OPEN ITAPIPOCA 2026.",
};

export default function OnItapipocaLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <>{children}</>;
}
