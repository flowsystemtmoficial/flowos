import { useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { KeyRound, Loader2 } from "lucide-react";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
  AlertDialogTrigger,
} from "@/components/ui/alert-dialog";
import { Button } from "@/components/ui/button";
import { useToast } from "@/hooks/use-toast";

const DEFAULT_STUDENT_PASSWORD = "aluno123";

type Props = {
  token: string;
  memberId: Id<"members">;
  memberName: string;
  memberEmail?: string;
  trigger?: React.ReactNode;
  open?: boolean;
  onOpenChange?: (open: boolean) => void;
  onSuccess?: () => void;
};

export function ResetMemberPasswordDialog({
  token,
  memberId,
  memberName,
  memberEmail,
  trigger,
  open: controlledOpen,
  onOpenChange: controlledOnOpenChange,
  onSuccess,
}: Props) {
  const { toast } = useToast();
  const [internalOpen, setInternalOpen] = useState(false);
  const [isResetting, setIsResetting] = useState(false);
  const resetMemberPassword = useMutation(api.members.resetMemberPassword);

  const open = controlledOpen ?? internalOpen;
  const setOpen = controlledOnOpenChange ?? setInternalOpen;

  if (!memberEmail) {
    return null;
  }

  const handleReset = async () => {
    setIsResetting(true);
    try {
      await resetMemberPassword({ token, memberId });
      toast({
        title: "Senha redefinida",
        description: `${memberName} precisará definir uma nova senha no próximo login. Senha temporária: ${DEFAULT_STUDENT_PASSWORD}`,
      });
      setOpen(false);
      onSuccess?.();
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Não foi possível redefinir a senha.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsResetting(false);
    }
  };

  return (
    <AlertDialog open={open} onOpenChange={setOpen}>
      {trigger !== undefined ? (
        <AlertDialogTrigger asChild>{trigger}</AlertDialogTrigger>
      ) : controlledOpen === undefined ? (
        <AlertDialogTrigger asChild>
          <Button variant="outline" size="sm" className="gap-2">
            <KeyRound className="h-4 w-4" />
            Redefinir senha
          </Button>
        </AlertDialogTrigger>
      ) : null}
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>Redefinir senha de {memberName}?</AlertDialogTitle>
          <AlertDialogDescription className="space-y-2">
            <span className="block">
              A senha será redefinida para{" "}
              <code className="bg-muted px-1 rounded">{DEFAULT_STUDENT_PASSWORD}</code>. Todas as
              sessões ativas serão encerradas.
            </span>
            <span className="block">
              No próximo login, o membro precisará criar uma nova senha antes de acessar o painel.
              Informe a senha temporária a ele.
            </span>
          </AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel disabled={isResetting}>Cancelar</AlertDialogCancel>
          <AlertDialogAction
            onClick={(e) => {
              e.preventDefault();
              void handleReset();
            }}
            disabled={isResetting}
          >
            {isResetting ? (
              <>
                <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                Redefinindo...
              </>
            ) : (
              "Redefinir senha"
            )}
          </AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
