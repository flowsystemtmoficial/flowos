import { Button } from "@/components/ui/button";
import {
  ChevronDown,
  MessageCircle,
  Copy,
  MessageSquare,
  Flag,
  Rocket,
  Settings,
  XCircle,
  Image,
} from "lucide-react";
import { openWhatsApp } from "@/lib/crm/whatsapp";
import { CRM_MESSAGE_TEMPLATES } from "@/lib/crm/messages";
import { useToast } from "@/hooks/use-toast";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import type { Id } from "@convex/_generated/dataModel";

type Props = {
  leadId: Id<"crmLeads">;
  whatsapp: string;
  onRegisterConversation: () => void;
  onUpdateStatus: (status: string) => void;
  onSetNextAction: () => void;
  compact?: boolean;
};

export function LeadQuickActions({
  whatsapp,
  onRegisterConversation,
  onUpdateStatus,
  onSetNextAction,
  compact,
}: Props) {
  const { toast } = useToast();
  const size = compact ? "sm" : "default";

  const copyFollowUp = () => {
    const tpl = CRM_MESSAGE_TEMPLATES.find((t) => t.id === "follow_up_sem_resposta");
    if (tpl) {
      void navigator.clipboard.writeText(tpl.body);
      toast({ title: "Mensagem copiada" });
    }
  };

  return (
    <div className={`${compact ? "" : "mt-2"}`}>
      <DropdownMenu>
        <DropdownMenuTrigger asChild>
          <Button size={size} variant="outline">
            Ações <ChevronDown className="h-4 w-4 ml-2" />
          </Button>
        </DropdownMenuTrigger>
        <DropdownMenuContent align="start" className="w-56">
          <DropdownMenuLabel>Ações</DropdownMenuLabel>
          <DropdownMenuSeparator />

          <DropdownMenuItem onClick={() => openWhatsApp(whatsapp)}>
            <MessageCircle className="h-4 w-4" />
            WhatsApp
          </DropdownMenuItem>
          <DropdownMenuItem onClick={copyFollowUp}>
            <Copy className="h-4 w-4" />
            Copiar follow-up
          </DropdownMenuItem>
          <DropdownMenuItem onClick={onRegisterConversation}>
            <MessageSquare className="h-4 w-4" />
            Registrar conversa
          </DropdownMenuItem>
          <DropdownMenuItem onClick={onSetNextAction}>
            <Flag className="h-4 w-4" />
            Definir próxima ação
          </DropdownMenuItem>

          <DropdownMenuSeparator />
          <DropdownMenuLabel>Status rápido</DropdownMenuLabel>

          <DropdownMenuItem onClick={() => onUpdateStatus("sem_resposta")}>
            Sem resposta
          </DropdownMenuItem>
          <DropdownMenuItem onClick={() => onUpdateStatus("piloto_aceito")}>
            <Rocket className="h-4 w-4" />
            Piloto aceito
          </DropdownMenuItem>
          <DropdownMenuItem onClick={() => onUpdateStatus("configuracao_pendente")}>
            <Settings className="h-4 w-4" />
            Configuração pendente
          </DropdownMenuItem>
          <DropdownMenuItem
            className="text-destructive focus:text-destructive"
            onClick={() => onUpdateStatus("perdido")}
          >
            <XCircle className="h-4 w-4" />
            Perdido
          </DropdownMenuItem>

          <DropdownMenuSeparator />
          <DropdownMenuItem
            onClick={() => {
              const tpl = CRM_MESSAGE_TEMPLATES.find((t) => t.id === "logo_3d");
              if (tpl) {
                void navigator.clipboard.writeText(tpl.body);
                openWhatsApp(whatsapp, tpl.body);
              }
            }}
          >
            <Image className="h-4 w-4" />
            Logo 3D
          </DropdownMenuItem>
        </DropdownMenuContent>
      </DropdownMenu>
    </div>
  );
}
