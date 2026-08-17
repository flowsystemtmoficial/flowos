import { useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import {
  ChevronDown,
  Handshake,
  KeyRound,
  Loader2,
  MessageCircle,
  MoreHorizontal,
  Pause,
  Play,
  Trash2,
  Wallet,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import { useToast } from "@/hooks/use-toast";
import { formatCurrency } from "@/lib/utils";
import { isAdminInstructorExempt, memberRoleLabel } from "@/lib/membersRoutes";
import { ResetMemberPasswordDialog } from "@/components/members/ResetMemberPasswordDialog";

export type InstructorQuickActionsInstructor = {
  _id: Id<"members">;
  name: string;
  email?: string;
  phone?: string;
  roles?: string[];
  planType?: "monthly" | "daily";
  planId?: Id<"plans">;
  partnershipApprovalStatus?: "pending" | "approved" | "rejected";
  monthlyAmount?: number;
};

type Props = {
  token: string;
  instructor: InstructorQuickActionsInstructor;
  statusKey: "pending" | "active" | "inactive";
  referenceMonth?: string;
  onDeleted?: () => void;
  onUpdated?: () => void;
  compact?: boolean;
};

export function InstructorQuickActions({
  token,
  instructor,
  statusKey,
  referenceMonth,
  onDeleted,
  onUpdated,
  compact,
}: Props) {
  const { toast } = useToast();
  const size = compact ? "sm" : "default";

  const [deleteOpen, setDeleteOpen] = useState(false);
  const [resetPasswordOpen, setResetPasswordOpen] = useState(false);
  const [convertPartnershipOpen, setConvertPartnershipOpen] = useState(false);
  const [removePartnershipOpen, setRemovePartnershipOpen] = useState(false);
  const [isDeleting, setIsDeleting] = useState(false);
  const [isUpdatingStatus, setIsUpdatingStatus] = useState(false);
  const [isConverting, setIsConverting] = useState(false);
  const [isRemovingPartnership, setIsRemovingPartnership] = useState(false);

  const updateStatus = useMutation(api.members.updateStatus);
  const deleteInstructor = useMutation(api.members.deleteInstructor);
  const convertToPartnership = useMutation(api.members.convertToPartnership);
  const rejectPartnership = useMutation(api.members.rejectPartnership);

  const whatsappUrl = instructor.phone
    ? `https://wa.me/55${instructor.phone.replace(/\D/g, "")}`
    : null;

  const otherRoles = instructor.roles?.filter((r) => r !== "instructor") ?? [];
  const hasOtherRoles = otherRoles.length > 0;
  const isBillingExempt = isAdminInstructorExempt(instructor.roles);

  const isMonthly = instructor.planType !== "daily";
  const hasBilling = Boolean(instructor.planId);
  const isPartnership =
    instructor.partnershipApprovalStatus === "pending" ||
    instructor.partnershipApprovalStatus === "approved";
  const isPartnershipPending = instructor.partnershipApprovalStatus === "pending";
  const restoredMonthlyAmount = instructor.monthlyAmount ?? 0;

  const showWhatsApp = Boolean(whatsappUrl);
  const showConvertPartnership =
    !isBillingExempt && statusKey === "active" && isMonthly && hasBilling && !isPartnership;
  const showConvertToMonthly = !isBillingExempt && isPartnership;
  const showInactivate = statusKey === "active";
  const showReactivate = statusKey === "inactive";
  const showResetPassword = Boolean(instructor.email);

  const handleStatusChange = async (status: "active" | "inactive") => {
    setIsUpdatingStatus(true);
    try {
      await updateStatus({ token, id: instructor._id, status });
      toast({
        title: status === "active" ? "Instrutor reativado" : "Instrutor inativado",
      });
      onUpdated?.();
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Não foi possível atualizar o status.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsUpdatingStatus(false);
    }
  };

  const handleConvertPartnership = async () => {
    setIsConverting(true);
    try {
      await convertToPartnership({
        token,
        studentId: instructor._id,
        referenceMonth,
      });
      toast({
        title: "Parceria ativada",
        description: `${instructor.name} agora está isento da mensalidade.`,
      });
      setConvertPartnershipOpen(false);
      onUpdated?.();
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Não foi possível converter para parceria.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsConverting(false);
    }
  };

  const handleRemovePartnership = async () => {
    setIsRemovingPartnership(true);
    try {
      await rejectPartnership({ token, studentId: instructor._id });
      toast({
        title: isPartnershipPending ? "Parceria rejeitada" : "Parceria removida",
        description: "A mensalidade do instrutor foi restaurada.",
      });
      setRemovePartnershipOpen(false);
      onUpdated?.();
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Não foi possível remover a parceria.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsRemovingPartnership(false);
    }
  };

  const handleDelete = async () => {
    setIsDeleting(true);
    try {
      const result = await deleteInstructor({ token, id: instructor._id });
      setDeleteOpen(false);
      if (result.outcome === "role_removed") {
        toast({
          title: "Papel de instrutor removido",
          description: `${instructor.name} não é mais instrutor.`,
        });
      } else {
        toast({
          title: "Instrutor excluído",
          description: `${instructor.name} foi removido.`,
        });
      }
      onDeleted?.();
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Não foi possível excluir.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsDeleting(false);
    }
  };

  const menuContent = (
    <>
      <DropdownMenuLabel>Ações</DropdownMenuLabel>
      <DropdownMenuSeparator />

      {showWhatsApp && (
        <DropdownMenuItem asChild>
          <a href={whatsappUrl!} target="_blank" rel="noopener noreferrer">
            <MessageCircle className="h-4 w-4" />
            WhatsApp
          </a>
        </DropdownMenuItem>
      )}

      {showConvertPartnership && (
        <DropdownMenuItem onClick={() => setConvertPartnershipOpen(true)} disabled={isConverting}>
          <Handshake className="h-4 w-4" />
          Converter para parceria
        </DropdownMenuItem>
      )}

      {showConvertToMonthly && (
        <DropdownMenuItem
          onClick={() => setRemovePartnershipOpen(true)}
          disabled={isRemovingPartnership}
        >
          <Wallet className="h-4 w-4" />
          Mudar para mensalidade
        </DropdownMenuItem>
      )}

      {(showInactivate || showReactivate) && <DropdownMenuSeparator />}

      {showInactivate && (
        <DropdownMenuItem
          onClick={() => void handleStatusChange("inactive")}
          disabled={isUpdatingStatus}
        >
          <Pause className="h-4 w-4" />
          Inativar
        </DropdownMenuItem>
      )}

      {showReactivate && (
        <DropdownMenuItem
          onClick={() => void handleStatusChange("active")}
          disabled={isUpdatingStatus}
        >
          <Play className="h-4 w-4" />
          Reativar
        </DropdownMenuItem>
      )}

      <DropdownMenuSeparator />

      {showResetPassword && (
        <DropdownMenuItem onClick={() => setResetPasswordOpen(true)}>
          <KeyRound className="h-4 w-4" />
          Redefinir senha
        </DropdownMenuItem>
      )}

      <DropdownMenuItem
        className="text-destructive focus:text-destructive"
        onClick={() => setDeleteOpen(true)}
      >
        <Trash2 className="h-4 w-4" />
        Excluir instrutor
      </DropdownMenuItem>
    </>
  );

  return (
    <>
      <DropdownMenu>
        <DropdownMenuTrigger asChild>
          {compact ? (
            <Button size={size} variant="outline" className="shrink-0 px-3">
              <MoreHorizontal className="h-4 w-4" />
            </Button>
          ) : (
            <Button size={size} variant="outline" className="shrink-0">
              Mais ações
              <ChevronDown className="h-4 w-4 ml-2" />
            </Button>
          )}
        </DropdownMenuTrigger>
        <DropdownMenuContent align="end" className="w-56">
          {menuContent}
        </DropdownMenuContent>
      </DropdownMenu>

      <AlertDialog open={deleteOpen} onOpenChange={setDeleteOpen}>
        <AlertDialogContent className="bg-card border-card-border">
          <AlertDialogHeader>
            <AlertDialogTitle>Excluir instrutor?</AlertDialogTitle>
            <AlertDialogDescription asChild>
              <div className="space-y-2 text-sm text-muted-foreground">
                {hasOtherRoles ? (
                  <p>
                    O papel de instrutor de{" "}
                    <strong className="text-foreground">{instructor.name}</strong> será removido.
                    Turmas vinculadas ficarão sem instrutor atribuído. Os demais papéis (
                    {otherRoles.map((r) => memberRoleLabel(r)).join(", ")}) permanecem.
                  </p>
                ) : (
                  <p>
                    O cadastro de <strong className="text-foreground">{instructor.name}</strong>{" "}
                    será removido permanentemente. Turmas vinculadas ficarão sem instrutor
                    atribuído.
                  </p>
                )}
              </div>
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel disabled={isDeleting}>Cancelar</AlertDialogCancel>
            <AlertDialogAction
              onClick={(e) => {
                e.preventDefault();
                void handleDelete();
              }}
              disabled={isDeleting}
              className="bg-red-600 hover:bg-red-700"
            >
              {isDeleting ? (
                <>
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                  Excluindo...
                </>
              ) : (
                "Excluir"
              )}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>

      <AlertDialog open={convertPartnershipOpen} onOpenChange={setConvertPartnershipOpen}>
        <AlertDialogContent className="bg-card border-card-border">
          <AlertDialogHeader>
            <AlertDialogTitle>Converter para parceria?</AlertDialogTitle>
            <AlertDialogDescription>
              <strong className="text-foreground">{instructor.name}</strong> passará a ter
              mensalidade isenta (R$ 0,00) e o status de pagamento será marcado como pago. Cobranças
              em aberto do mês de referência serão encerradas.
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel disabled={isConverting}>Cancelar</AlertDialogCancel>
            <AlertDialogAction
              onClick={(e) => {
                e.preventDefault();
                void handleConvertPartnership();
              }}
              disabled={isConverting}
              className="bg-violet-600 hover:bg-violet-700"
            >
              {isConverting ? (
                <>
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                  Convertendo...
                </>
              ) : (
                "Confirmar parceria"
              )}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>

      <AlertDialog open={removePartnershipOpen} onOpenChange={setRemovePartnershipOpen}>
        <AlertDialogContent className="bg-card border-card-border">
          <AlertDialogHeader>
            <AlertDialogTitle>
              {isPartnershipPending ? "Mudar para mensalidade?" : "Remover parceria?"}
            </AlertDialogTitle>
            <AlertDialogDescription>
              {isPartnershipPending ? (
                <>
                  O pedido de parceria será rejeitado e a mensalidade de{" "}
                  <strong className="text-foreground">{instructor.name}</strong> voltará a ser
                  cobrada ({formatCurrency(restoredMonthlyAmount)}).
                </>
              ) : (
                <>
                  A isenção de <strong className="text-foreground">{instructor.name}</strong> será
                  encerrada e a mensalidade voltará a ser cobrada normalmente (
                  {formatCurrency(restoredMonthlyAmount)}).
                </>
              )}
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel disabled={isRemovingPartnership}>Cancelar</AlertDialogCancel>
            <AlertDialogAction
              onClick={(e) => {
                e.preventDefault();
                void handleRemovePartnership();
              }}
              disabled={isRemovingPartnership}
              className="bg-red-600 hover:bg-red-700"
            >
              {isRemovingPartnership ? (
                <>
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                  {isPartnershipPending ? "Alterando..." : "Removendo..."}
                </>
              ) : (
                "Mudar para mensalidade"
              )}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>

      {showResetPassword && (
        <ResetMemberPasswordDialog
          token={token}
          memberId={instructor._id}
          memberName={instructor.name}
          memberEmail={instructor.email}
          open={resetPasswordOpen}
          onOpenChange={setResetPasswordOpen}
          onSuccess={onUpdated}
        />
      )}
    </>
  );
}
