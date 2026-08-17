import { motion } from "framer-motion";
import { Ticket, UserCheck } from "lucide-react";
import { PortalScreenCard } from "@/components/portal/PortalChrome";
import { PortalActionList, type PortalAction } from "@/components/portal/PortalActionList";
import { formatCurrency } from "@/lib/utils";

type DailyPassAudienceScreenProps = {
  primaryColor: string;
  dailyAmount?: number;
  onNewPayment: () => void;
  onExistingRegistration: () => void;
};

export function DailyPassAudienceScreen({
  primaryColor,
  dailyAmount,
  onNewPayment,
  onExistingRegistration,
}: DailyPassAudienceScreenProps) {
  const actions: PortalAction[] = [
    {
      id: "new",
      icon: Ticket,
      title: "Novo pagamento",
      description:
        dailyAmount != null
          ? `Pague uma diária ou pacote sem buscar cadastro — a partir de ${formatCurrency(dailyAmount)}.`
          : "Informe seus dados e pague uma diária ou pacote de aulas.",
      onClick: onNewPayment,
      featured: true,
    },
    {
      id: "existing",
      icon: UserCheck,
      title: "Já tenho cadastro",
      description: "Busque seu nome na academia e pague com os dados já salvos.",
      onClick: onExistingRegistration,
    },
  ];

  return (
    <motion.div
      key="daily-audience"
      initial={{ opacity: 0, y: 12 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0, y: -8 }}
      transition={{ duration: 0.35 }}
    >
      <PortalScreenCard
        primaryColor={primaryColor}
        title="Pagar diária"
        description="Escolha como deseja pagar."
      >
        <PortalActionList actions={actions} primaryColor={primaryColor} />
      </PortalScreenCard>
    </motion.div>
  );
}
