import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Área do Atleta",
  description:
    "Gerencie sua inscrição, acompanhe o pagamento Pix e complete sua ficha no OPEN ITAPIPOCA.",
};

export default function AreaAtletaLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <>{children}</>;
}
