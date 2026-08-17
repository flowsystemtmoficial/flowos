import { useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Ban, Loader2, Trash2 } from "lucide-react";
import { Button } from "@/components/ui/button";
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
import { cn } from "@/lib/utils";

type OrderStatus = "pending_payment" | "paid" | "cancelled";

type StoreOrderAdminActionsProps = {
  token: string;
  orderId: Id<"storeOrders">;
  status: OrderStatus;
  layout?: "row" | "stack";
  className?: string;
  onSuccess?: (action: "cancel" | "delete") => void;
};

export function StoreOrderAdminActions({
  token,
  orderId,
  status,
  layout = "row",
  className,
  onSuccess,
}: StoreOrderAdminActionsProps) {
  const { toast } = useToast();
  const cancelOrder = useMutation(api.store.cancelAdminOrder);
  const deleteOrder = useMutation(api.store.deleteAdminOrder);

  const [confirmCancel, setConfirmCancel] = useState(false);
  const [confirmDelete, setConfirmDelete] = useState(false);
  const [isCancelling, setIsCancelling] = useState(false);
  const [isDeleting, setIsDeleting] = useState(false);

  const canCancel = status === "pending_payment";
  const canDelete = status === "cancelled";

  if (!canCancel && !canDelete) return null;

  const onCancel = async () => {
    setIsCancelling(true);
    try {
      await cancelOrder({ token, orderId });
      toast({
        title: "Pedido cancelado",
        description: "O estoque foi devolvido e o pagamento pendente foi encerrado.",
      });
      setConfirmCancel(false);
      onSuccess?.("cancel");
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : "Tente novamente.";
      toast({
        variant: "destructive",
        title: "Não foi possível cancelar",
        description: message,
      });
    } finally {
      setIsCancelling(false);
    }
  };

  const onDelete = async () => {
    setIsDeleting(true);
    try {
      await deleteOrder({ token, orderId });
      toast({
        title: "Pedido excluído",
        description: "O registro foi removido permanentemente.",
      });
      setConfirmDelete(false);
      onSuccess?.("delete");
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : "Tente novamente.";
      toast({
        variant: "destructive",
        title: "Não foi possível excluir",
        description: message,
      });
    } finally {
      setIsDeleting(false);
    }
  };

  return (
    <>
      <div
        className={cn(
          layout === "row" ? "flex flex-wrap items-center gap-2" : "flex flex-col gap-2 w-full",
          className,
        )}
      >
        {canCancel && (
          <Button
            type="button"
            variant="outline"
            size="sm"
            className={cn(
              "h-10 border-amber-500/30 text-amber-400 hover:bg-amber-500/10 hover:text-amber-300",
              layout === "stack" && "w-full",
            )}
            onClick={() => setConfirmCancel(true)}
          >
            <Ban className="w-4 h-4 mr-1.5" />
            Cancelar
          </Button>
        )}
        {canDelete && (
          <Button
            type="button"
            variant="outline"
            size="sm"
            className={cn(
              "h-10 border-red-500/30 text-red-400 hover:bg-red-500/10 hover:text-red-300",
              layout === "stack" && "w-full",
            )}
            onClick={() => setConfirmDelete(true)}
          >
            <Trash2 className="w-4 h-4 mr-1.5" />
            Excluir
          </Button>
        )}
      </div>

      <AlertDialog open={confirmCancel} onOpenChange={setConfirmCancel}>
        <AlertDialogContent className="bg-card border-card-border text-foreground">
          <AlertDialogHeader>
            <AlertDialogTitle>Cancelar pedido?</AlertDialogTitle>
            <AlertDialogDescription>
              O pedido ficará como cancelado, o estoque dos produtos será devolvido e um Pix
              pendente será encerrado quando aplicável.
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel className="border-card-border">Voltar</AlertDialogCancel>
            <AlertDialogAction
              className="bg-amber-600 hover:bg-amber-600/90"
              disabled={isCancelling}
              onClick={(e) => {
                e.preventDefault();
                void onCancel();
              }}
            >
              {isCancelling ? (
                <>
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                  Cancelando...
                </>
              ) : (
                "Confirmar cancelamento"
              )}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>

      <AlertDialog open={confirmDelete} onOpenChange={setConfirmDelete}>
        <AlertDialogContent className="bg-card border-card-border text-foreground">
          <AlertDialogHeader>
            <AlertDialogTitle>Excluir pedido?</AlertDialogTitle>
            <AlertDialogDescription>
              Esta ação é permanente. O pedido cancelado e o pagamento associado (se não pago) serão
              removidos do sistema.
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel className="border-card-border">Voltar</AlertDialogCancel>
            <AlertDialogAction
              className="bg-destructive hover:bg-destructive/90"
              disabled={isDeleting}
              onClick={(e) => {
                e.preventDefault();
                void onDelete();
              }}
            >
              {isDeleting ? (
                <>
                  <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                  Excluindo...
                </>
              ) : (
                "Excluir permanentemente"
              )}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </>
  );
}
