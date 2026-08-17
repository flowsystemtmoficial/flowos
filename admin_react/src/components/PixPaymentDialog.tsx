import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogContent,
  AlertDialogFooter,
} from "@/components/ui/alert-dialog";
import {
  PixPaymentPageContent,
  type PixPaymentData,
} from "@/components/payments/PixPaymentPageContent";

export type { PixPaymentData };

type PixPaymentDialogProps = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  pixData: PixPaymentData | null;
  amount: number;
  paymentLabel?: string;
  pixError?: string | null;
};

export function PixPaymentDialog({
  open,
  onOpenChange,
  pixData,
  amount,
  paymentLabel = "Pagamento via Pix",
  pixError,
}: PixPaymentDialogProps) {
  return (
    <AlertDialog open={open} onOpenChange={onOpenChange}>
      <AlertDialogContent className="w-[min(100%,28rem)] sm:max-w-lg max-h-[min(95vh,900px)] overflow-y-auto overflow-x-hidden p-4 sm:p-6">
        <PixPaymentPageContent
          amount={amount}
          paymentLabel={paymentLabel}
          pixCode={pixData?.qr_code}
          pixError={pixError ?? pixData?.pixError}
          showBackButton={false}
        />
        <AlertDialogFooter>
          <AlertDialogAction className="w-full sm:w-auto">Fechar</AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
