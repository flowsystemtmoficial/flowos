import { useMemo, useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Doc, Id } from "@convex/_generated/dataModel";
import { Link } from "wouter";
import { Clock, DollarSign, Loader2, User } from "lucide-react";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { MEMBERS_ROUTES } from "@/lib/membersRoutes";
import { getCurrentReferenceMonth } from "@/lib/referenceMonth";
import { isCashPendingApproval } from "@/lib/paymentDisplayStatus";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { HomeInboxActionGrid, HomeInboxMemberCard } from "./HomeInboxMemberCard";

type PendingMember = {
  _id: Id<"members">;
  name: string;
  avatarUrl?: string | null;
  pendingPayment: Doc<"payments">;
};

export function HomeInboxPendingPaymentsPanel() {
  const { token } = useAuth();
  const { toast } = useToast();
  const [markingId, setMarkingId] = useState<Id<"members"> | null>(null);

  const referenceMonth = useMemo(() => getCurrentReferenceMonth(), []);

  const pendingStudents = useQuery(
    api.members.listPendingWithPayments,
    token ? { token, referenceMonth } : "skip",
  );

  const updatePaymentStatus = useMutation(api.members.updatePaymentStatus);
  const approveCashPayment = useMutation(api.payments.approveCashPayment);

  const handleMarkPaid = async (member: PendingMember) => {
    if (!token) return;
    setMarkingId(member._id);
    try {
      if (isCashPendingApproval(member.pendingPayment)) {
        await approveCashPayment({
          token,
          paymentId: member.pendingPayment._id,
        });
      } else {
        await updatePaymentStatus({ token, id: member._id, status: "paid" });
      }
      toast({
        title: "Pagamento confirmado",
        description: `${member.name} marcado como pago.`,
      });
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Não foi possível confirmar o pagamento.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setMarkingId(null);
    }
  };

  if (pendingStudents === undefined) {
    return (
      <div className="space-y-3 py-2">
        {Array.from({ length: 2 }).map((_, i) => (
          <Skeleton key={i} className="h-40 rounded-2xl" />
        ))}
      </div>
    );
  }

  if (pendingStudents.length === 0) {
    return (
      <p className="text-xs text-muted-foreground text-center py-4">
        Nenhuma confirmação de pagamento pendente.
      </p>
    );
  }

  return (
    <div className="space-y-3 max-h-[60vh] overflow-y-auto overflow-x-hidden w-full min-w-0">
      {(pendingStudents as PendingMember[]).map((member) => {
        const isMarking = markingId === member._id;
        const amount = member.pendingPayment.expectedAmount;
        const isCashPending = isCashPendingApproval(member.pendingPayment);

        return (
          <HomeInboxMemberCard
            key={member._id}
            memberId={member._id}
            name={member.name}
            subtitle="Aguardando confirmação"
            amount={amount}
            amountClassName="text-amber-500"
            avatarUrl={member.avatarUrl}
            meta={
              <p className="text-[10px] font-bold text-amber-400/80 uppercase tracking-wide mt-0.5 flex items-center gap-1">
                <Clock className="w-3 h-3" />
                {isCashPending ? "Pagamento em dinheiro" : "Confirmação necessária"}
              </p>
            }
            badge={
              <Badge
                variant="outline"
                className="mt-1.5 text-[9px] border-amber-500/30 text-amber-400 bg-amber-500/10"
              >
                Confirmar
              </Badge>
            }
          >
            <HomeInboxActionGrid>
              <Button
                type="button"
                size="sm"
                className="h-9 text-[10px] font-bold min-w-0 w-full border-emerald-500/40 text-emerald-500 hover:bg-emerald-500/10"
                variant="outline"
                disabled={isMarking}
                onClick={() => void handleMarkPaid(member)}
              >
                {isMarking ? (
                  <Loader2 className="w-3.5 h-3.5 animate-spin" />
                ) : (
                  <>
                    <DollarSign className="w-3.5 h-3.5 mr-1" />
                    Pago
                  </>
                )}
              </Button>
              <Button
                type="button"
                variant="outline"
                size="sm"
                className="h-9 text-[10px] font-bold border-card-border min-w-0 w-full"
                asChild
              >
                <Link href={MEMBERS_ROUTES.detail(member._id)}>
                  <User className="w-3.5 h-3.5 mr-1" />
                  Ver aluno
                </Link>
              </Button>
            </HomeInboxActionGrid>
          </HomeInboxMemberCard>
        );
      })}
    </div>
  );
}
