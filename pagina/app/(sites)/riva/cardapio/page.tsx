import type { Metadata } from "next";
import CardapioDigital from "@/components/riva/cardapio-digital";

export const metadata: Metadata = {
  title: "Cardápio Digital — Churrascaria O Riva",
  description:
    "Cardápio digital da Churrascaria O Riva em Itapipoca-CE. Picanha, costela, self-service, marmitas e bebidas. Peça pelo WhatsApp.",
  openGraph: {
    title: "Cardápio Digital — Churrascaria O Riva",
    description:
      "Churrasco na brasa, self-service e marmita quentinha na Praça da Prefeitura. Monte seu pedido e envie pelo WhatsApp.",
    type: "website",
  },
};

export default function RivaCardapioPage() {
  return <CardapioDigital />;
}
