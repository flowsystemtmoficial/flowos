import { useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import {
  Calendar,
  ChevronDown,
  Handshake,
  ImageOff,
  Loader2,
  MoreHorizontal,
  Pause,
  Play,
  Tag,
  Trash2,
  UserCheck,
  KeyRound,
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
import { ApplyStudentCouponDialog } from "@/components/students/ApplyStudentCouponDialog";
import { EditDailySessionDatesDialog } from "@/components/EditDailySessionDatesDialog";
import { ResetMemberPasswordDialog } from "@/components/members/ResetMemberPasswordDialog";

export type StudentQuickActionsStudent = {
  _id: Id<"members">;
  name: string;
  email?: string;
  avatarUrl?: string | null;
  finalAmount: number;
  monthlyAmount?: number;
  dueDay?: number;
  planType?: "monthly" | "daily";
  studentStatus?: "active" | "paused" | "inactive";
  paymentStatus?: "paid" | "pending" | "late";
  partnershipApprovalStatus?: "pending" | "approved" | "rejected";
  dailySessionDates?: string[];
  roles?: string[];
};

type Props = {
  token: string;
  student: StudentQuickActionsStudent;
  referenceMonth: string;
  couponsEnabled?: boolean;
  onDeleted?: () => void;
  onUpdated?: () => void;
  compact?: boolean;
};

function getChargeMessage(name: string, value: number, dueDay: number) {
  return `Olá, ${name}. Tudo bem? Sua mensalidade de ${formatCurrency(value)} com vencimento no dia ${dueDay} ainda está em aberto. Pode nos confirmar o pagamento?`;
}

export function StudentQuickActions({
  token,
  student,
  referenceMonth,
  couponsEnabled = true,
  onDeleted,
  onUpdated,
  compact,
}: Props) {
  const { toast } = useToast();
  const size = compact ? "sm" : "default";

  const [couponOpen, setCouponOpen] = useState(false);
  const [dailyDatesOpen, setDailyDatesOpen] = useState(false);
  const [deleteOpen, setDeleteOpen] = useState(false);
  const [convertPartnershipOpen, setConvertPartnershipOpen] = useState(false);
  const [removePartnershipOpen, setRemovePartnershipOpen] = useState(false);
  const [resetPasswordOpen, setResetPasswordOpen] = useState(false);
  const [removeAvatarOpen, setRemoveAvatarOpen] = useState(false);

  const [isDeleting, setIsDeleting] = useState(false);
  const [isConverting, setIsConverting] = useState(false);
  const [isRemovingPartnership, setIsRemovingPartnership] = useState(false);
  const [isRemovingAvatar, setIsRemovingAvatar] = useState(false);
  const [isUpdatingStatus, setIsUpdatingStatus] = useState(false);
  const [isMarkingCharged, setIsMarkingCharged] = useState(false);

  const deleteStudent = useMutation(api.members.deleteStudent);
  const convertToPartnership = useMutation(api.members.convertToPartnership);
  const rejectPartnership = useMutation(api.members.rejectPartnership);
  const updateStudentStatus = useMutation(api.members.updateStudentStatus);
  const createCharge = useMutation(api.charges.createCharge);
  const removeStudentAvatar = useMutation(api.members.removeStudentAvatarByStudentId);

  const isMonthly = student.planType !== "daily";
  const isPartnership =
    student.partnershipApprovalStatus === "pending" ||
    student.partnershipApprovalStatus === "approved";
  const hasOtherRoles = (student.roles?.filter((r) => r !== "student").length ?? 0) > 0;

  const showCoupon =
    couponsEnabled && isMonthly && student.partnershipApprovalStatus !== "approved";
  const showConvertPartnership = isMonthly && !isPartnership;
  const showConvertToMonthly =
    student.partnershipApprovalStatus === "pending" ||
    student.partnershipApprovalStatus === "approved";
  const isPartnershipPending = student.partnershipApprovalStatus === "pending";
  const restoredMonthlyAmount = student.monthlyAmount ?? student.finalAmount;
  const showDailyDates = student.planType === "daily";
  const showPause = student.studentStatus === "active";
  const showReactivate = student.studentStatus === "paused" || student.studentStatus === "inactive";
  const showMarkCharged = student.paymentStatus === "late";
  const showResetPassword = Boolean(student.email);
  const showRemoveAvatar = Boolean(student.avatarUrl);

  const handleDelete = async () => {
    setIsDeleting(true);
    try {
      await deleteStudent({ token, id: student._id });
      toast({ title: "Aluno excluído", description: `${student.name} foi removido.` });
      setDeleteOpen(false);
      onDeleted?.();
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Não foi possível excluir.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsDeleting(false);
    }
  };

  const handleConvertPartnership = async () => {
    setIsConverting(true);
    try {
      await convertToPartnership({
        token,
        studentId: student._id,
        referenceMonth,
      });
      toast({
        title: "Parceria ativada",
        description: `${student.name} agora está isento da mensalidade.`,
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
      await rejectPartnership({ token, studentId: student._id });
      toast({
        title: isPartnershipPending ? "Parceria rejeitada" : "Parceria removida",
        description: "A mensalidade do aluno foi restaurada.",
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

  const handleStatusChange = async (status: "active" | "paused" | "inactive") => {
    setIsUpdatingStatus(true);
    try {
      await updateStudentStatus({ token, id: student._id, status });
      const labels = {
        active: "reativado",
        paused: "pausado",
        inactive: "inativado",
      };
      toast({ title: `Aluno ${labels[status]}` });
      onUpdated?.();
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Não foi possível atualizar o status.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsUpdatingStatus(false);
    }
  };

  const handleMarkCharged = async () => {
    const dueDay = student.dueDay ?? 1;
    setIsMarkingCharged(true);
    try {
      await createCharge({
        token,
        studentId: student._id,
        message: getChargeMessage(student.name, student.finalAmount, dueDay),
      });
      toast({
        title: "Marcado como cobrado",
        description: `A cobrança para ${student.name} foi registrada.`,
      });
      onUpdated?.();
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Não foi possível registrar a cobrança.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsMarkingCharged(false);
    }
  };

  const handleRemoveAvatar = async () => {
    setIsRemovingAvatar(true);
    try {
      await removeStudentAvatar({ token, studentId: student._id });
      toast({
        title: "Foto removida",
        description: `A foto de perfil de ${student.name} foi removida.`,
      });
      setRemoveAvatarOpen(false);
      onUpdated?.();
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Não foi possível remover a foto.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsRemovingAvatar(false);
    }
  };

  const menuContent = (
    <>
      <DropdownMenuLabel>Ações</DropdownMenuLabel>
      <DropdownMenuSeparator />

      {showCoupon && (
        <DropdownMenuItem onClick={() => setCouponOpen(true)} disabled={isUpdatingStatus}>
          <Tag className="h-4 w-4" />
          Aplicar cupom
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

      {showDailyDates && (
        <DropdownMenuItem onClick={() => setDailyDatesOpen(true)}>
          <Calendar className="h-4 w-4" />
          Editar datas do pacote
        </DropdownMenuItem>
      )}

      {(showPause || showReactivate || showMarkCharged) && <DropdownMenuSeparator />}

      {showPause && (
        <DropdownMenuItem
          onClick={() => void handleStatusChange("paused")}
          disabled={isUpdatingStatus}
        >
          <Pause className="h-4 w-4" />
          Pausar aluno
        </DropdownMenuItem>
      )}

      {showReactivate && (
        <DropdownMenuItem
          onClick={() => void handleStatusChange("active")}
          disabled={isUpdatingStatus}
        >
          <Play className="h-4 w-4" />
          Reativar aluno
        </DropdownMenuItem>
      )}

      {showMarkCharged && (
        <DropdownMenuItem onClick={() => void handleMarkCharged()} disabled={isMarkingCharged}>
          <UserCheck className="h-4 w-4" />
          Marcar como cobrado
        </DropdownMenuItem>
      )}

      <DropdownMenuSeparator />

      {showRemoveAvatar && (
        <DropdownMenuItem onClick={() => setRemoveAvatarOpen(true)} disabled={isRemovingAvatar}>
          <ImageOff className="h-4 w-4" />
          Remover foto de perfil
        </DropdownMenuItem>
      )}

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
        Excluir aluno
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

      <ApplyStudentCouponDialog
        open={couponOpen}
        onOpenChange={setCouponOpen}
        token={token}
        studentId={student._id}
        studentName={student.name}
        onApplied={onUpdated}
      />

      <EditDailySessionDatesDialog
        open={dailyDatesOpen}
        onOpenChange={setDailyDatesOpen}
        token={token}
        studentId={student._id}
        studentName={student.name}
        initialDates={student.dailySessionDates ?? []}
        onSaved={onUpdated}
      />

      <AlertDialog open={deleteOpen} onOpenChange={setDeleteOpen}>
        <AlertDialogContent className="bg-card border-card-border">
          <AlertDialogHeader>
            <AlertDialogTitle>Excluir aluno?</AlertDialogTitle>
            <AlertDialogDescription asChild>
              <div className="space-y-2 text-sm text-muted-foreground">
                <p>
                  O cadastro de <strong className="text-foreground">{student.name}</strong> será
                  removido permanentemente, incluindo pagamentos, presença, matrículas e conta
                  vinculada (se houver).
                </p>
                {hasOtherRoles && (
                  <p className="text-amber-600 dark:text-amber-400 font-medium">
                    Este membro também possui outros papéis (
                    {student.roles?.filter((r) => r !== "student").join(", ")}). Todo o cadastro
                    será apagado, não apenas o papel de aluno.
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
              <strong className="text-foreground">{student.name}</strong> passará a ter mensalidade
              isenta (R$ 0,00) e o status de pagamento será marcado como pago. Cobranças em aberto
              do mês de referência serão encerradas.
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
                  <strong className="text-foreground">{student.name}</strong> voltará a ser cobrada
                  ({formatCurrency(restoredMonthlyAmount)}).
                </>
              ) : (
                <>
                  A isenção de <strong className="text-foreground">{student.name}</strong> será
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

      <AlertDialog open={removeAvatarOpen} onOpenChange={setRemoveAvatarOpen}>
        <AlertDialogContent className="bg-card border-card-border">
          <AlertDialogHeader>
            <AlertDialogTitle>Remover foto de perfil?</AlertDialogTitle>
            <AlertDialogDescription>
              A foto de <strong className="text-foreground">{student.name}</strong> será removida
              permanentemente. O avatar voltará a exibir as iniciais do nome.
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel disabled={isRemovingAvatar}>Cancelar</AlertDialogCancel>
            <AlertDialogAction
              onClick={(e) => {
                e.preventDefault();
                void handleRemoveAvatar();
              }}
              disabled={isRemovingAvatar}
              className="bg-red-600 hover:bg-red-700"
            >
              {isRemovingAvatar ? (
                <>
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                  Removendo...
                </>
              ) : (
                "Remover foto"
              )}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>

      {showResetPassword && (
        <ResetMemberPasswordDialog
          token={token}
          memberId={student._id}
          memberName={student.name}
          memberEmail={student.email}
          open={resetPasswordOpen}
          onOpenChange={setResetPasswordOpen}
          onSuccess={onUpdated}
        />
      )}
    </>
  );
}
