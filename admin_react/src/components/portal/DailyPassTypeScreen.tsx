import { motion } from "framer-motion";
import { Layers, Ticket } from "lucide-react";
import { PortalScreenCard } from "@/components/portal/PortalChrome";
import { PortalActionList, type PortalAction } from "@/components/portal/PortalActionList";
import { formatCurrency } from "@/lib/utils";
import type { DailyPassMode } from "@/components/portal/DailyPassCheckoutForm";

type DailyPassTypeScreenProps = {
  primaryColor: string;
  dailyAmount?: number;
  onSelect: (mode: DailyPassMode) => void;
};

export function DailyPassTypeScreen({
  primaryColor,
  dailyAmount,
  onSelect,
}: DailyPassTypeScreenProps) {
  const priceHint = dailyAmount != null ? formatCurrency(dailyAmount) : null;

  const actions: PortalAction[] = [
    {
      id: "single",
      icon: Ticket,
      title: "1 diária",
      description: priceHint
        ? `Um treino avulso — ${priceHint} por aula.`
        : "Pague uma aula e treine no dia escolhido.",
      onClick: () => onSelect("single"),
      featured: true,
    },
    {
      id: "pack",
      icon: Layers,
      title: "Várias aulas",
      description: priceHint
        ? `Monte um pacote com várias datas — ${priceHint} por aula.`
        : "Escolha as datas de cada treino e pague o pacote.",
      onClick: () => onSelect("pack"),
    },
  ];

  return (
    <motion.div
      key="daily-type"
      initial={{ opacity: 0, y: 12 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0, y: -8 }}
      transition={{ duration: 0.35 }}
    >
      <PortalScreenCard
        primaryColor={primaryColor}
        title="Novo pagamento"
        description="Quantas aulas você quer pagar?"
      >
        <PortalActionList actions={actions} primaryColor={primaryColor} />
      </PortalScreenCard>
    </motion.div>
  );
}
