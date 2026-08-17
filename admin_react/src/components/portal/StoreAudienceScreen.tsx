import { motion } from "framer-motion";
import { ShoppingBag, UserCheck } from "lucide-react";
import { PortalScreenCard } from "@/components/portal/PortalChrome";
import { PortalActionList, type PortalAction } from "@/components/portal/PortalActionList";

type StoreAudienceScreenProps = {
  primaryColor: string;
  onStudent: () => void;
  onClient: () => void;
};

export function StoreAudienceScreen({
  primaryColor,
  onStudent,
  onClient,
}: StoreAudienceScreenProps) {
  const actions: PortalAction[] = [
    {
      id: "student",
      icon: UserCheck,
      title: "Já sou aluno",
      description: "Busque seu nome no cadastro da academia e finalize com seus dados.",
      onClick: onStudent,
      featured: true,
    },
    {
      id: "client",
      icon: ShoppingBag,
      title: "Sou cliente",
      description: "Não é aluno? Compre informando nome, e-mail e telefone para retirada.",
      onClick: onClient,
    },
  ];

  return (
    <motion.div
      key="store-audience"
      initial={{ opacity: 0, y: 12 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0, y: -8 }}
      transition={{ duration: 0.35 }}
    >
      <PortalScreenCard
        primaryColor={primaryColor}
        title="Loja do Unidade"
        description="Quem está comprando?"
      >
        <PortalActionList actions={actions} primaryColor={primaryColor} />
      </PortalScreenCard>
    </motion.div>
  );
}
