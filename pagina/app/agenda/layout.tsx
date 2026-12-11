import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Agenda OS | Barber Luxury Club",
  description: "Agendamento online de altíssimo padrão. Agende seu estilo com os melhores barbeiros da cidade.",
};

export default function AgendaLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <>{children}</>;
}
