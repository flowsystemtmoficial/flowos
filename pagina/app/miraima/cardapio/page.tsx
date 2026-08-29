import type { Metadata } from "next";
import CardapioDigital from "@/components/miraima/cardapio-digital";

export const metadata: Metadata = {
  title: "Cardápio Digital — Barraca O Miraíma",
  description:
    "Cardápio digital da Barraca O Miraíma em Itapipoca-CE. Churrasco na brasa, carne de sol, baião, peixes e bebidas. Peça pelo WhatsApp.",
  openGraph: {
    title: "Cardápio Digital — Barraca O Miraíma",
    description:
      "Churrasco, baião, peixes e cerveja gelada na Praça da Prefeitura. Monte seu pedido e envie pelo WhatsApp.",
    type: "website",
  },
};

export default function MiraimaCardapioPage() {
  return <CardapioDigital />;
}
