import type { Metadata, Viewport } from "next";
import { eventoMetaDescription } from "@/app/(sites)/on-itapipoca/data/event";

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};

export const metadata: Metadata = {
  metadataBase: new URL("https://www.openitapipoca.com.br"),
  title: {
    default: "OPEN ITAPIPOCA 2026 — Campeonato de Jiu-Jitsu",
    template: "%s | OPEN ITAPIPOCA 2026",
  },
  description: eventoMetaDescription,
};

export default function OnItapipocaLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <>{children}</>;
}
