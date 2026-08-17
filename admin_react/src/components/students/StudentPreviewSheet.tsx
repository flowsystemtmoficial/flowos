import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Link } from "wouter";
import { useAuth } from "@/hooks/use-auth";
import { formatCurrency } from "@/lib/utils";
import { MEMBERS_ROUTES } from "@/lib/membersRoutes";
import { Sheet, SheetContent, SheetHeader, SheetTitle, SheetFooter } from "@/components/ui/sheet";
import { Button } from "@/components/ui/button";
import { StudentProfileCard, type StudentProfileData } from "./StudentProfileCard";
import { StudentPaymentHistory } from "./StudentPaymentHistory";
import { PaymentProofViewer } from "./PaymentProofViewer";
import { StudentMonthSummaryCard } from "./StudentMonthSummaryCard";
import { ExternalLink, Edit, MessageCircle, Loader2 } from "lucide-react";

type Props = {
  studentId: Id<"members"> | null;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  referenceMonth: string;
  initialStudent?: StudentProfileData | null;
};

function mapStudentToProfile(student: Record<string, unknown>): StudentProfileData {
  return {
    _id: student._id as string,
    name: student.name as string,
    avatarUrl: student.avatarUrl as string | undefined,
    phone: student.phone as string | undefined,
    email: student.email as string | undefined,
    cpf: student.cpf as string | undefined,
    birthDate: student.birthDate as string | undefined,
    studentStatus: student.studentStatus as StudentProfileData["studentStatus"],
    paymentStatus: student.paymentStatus as StudentProfileData["paymentStatus"],
    partnershipApprovalStatus: student.partnershipApprovalStatus as
      | StudentProfileData["partnershipApprovalStatus"]
      | undefined,
    cashApprovalStatus: student.cashApprovalStatus as
      | StudentProfileData["cashApprovalStatus"]
      | undefined,
    currentPaymentMethod: student.currentPaymentMethod as string | undefined,
    paymentProofStorageId: student.paymentProofStorageId as string | undefined,
    discountAmount: student.discountAmount as number | undefined,
    planType: student.planType as StudentProfileData["planType"],
    planName: student.planName as string | undefined,
    categoryName: student.categoryName as string | undefined,
    dueDay: student.dueDay as number | undefined,
    monthlyDueDate: student.monthlyDueDate as string | undefined,
    finalAmount: student.finalAmount as number,
    dailySessionDates: student.dailySessionDates as string[] | undefined,
    notes: student.notes as string | undefined,
  };
}

export function StudentPreviewSheet({
  studentId,
  open,
  onOpenChange,
  referenceMonth,
  initialStudent,
}: Props) {
  const { token } = useAuth();

  const student = useQuery(
    api.members.getById,
    studentId && token && open ? { token, id: studentId, referenceMonth } : "skip",
  );

  const displayStudent: StudentProfileData | null | undefined =
    student === undefined && initialStudent
      ? initialStudent
      : student
        ? mapStudentToProfile(student)
        : student;

  const isLoading = open && studentId && student === undefined && !initialStudent;

  const whatsappUrl =
    displayStudent?.paymentStatus === "late" && displayStudent.phone
      ? `https://wa.me/55${displayStudent.phone.replace(/\D/g, "")}?text=${encodeURIComponent(
          `Olá, ${displayStudent.name}. Tudo bem? Sua mensalidade de ${formatCurrency(displayStudent.finalAmount)} ainda está em aberto. Pode nos confirmar o pagamento?`,
        )}`
      : null;

  return (
    <>
      <Sheet open={open} onOpenChange={onOpenChange}>
        <SheetContent
          side="right"
          className="w-full sm:max-w-lg bg-background border-card-border overflow-y-auto flex flex-col"
        >
          <SheetHeader>
            <SheetTitle>Informações do aluno</SheetTitle>
          </SheetHeader>

          {isLoading ? (
            <div className="flex flex-1 items-center justify-center py-16">
              <Loader2 className="w-8 h-8 animate-spin text-orange-500" />
            </div>
          ) : !displayStudent ? (
            <p className="text-sm text-muted-foreground py-8">Aluno não encontrado.</p>
          ) : (
            <div className="flex flex-col gap-4 py-4 flex-1">
              <StudentProfileCard
                student={displayStudent}
                compact
                showPaymentStatus={false}
                showIdentityBadges={false}
              />

              <StudentMonthSummaryCard student={displayStudent} />

              {displayStudent.currentPaymentMethod === "pix" &&
                displayStudent.paymentProofStorageId && (
                  <PaymentProofViewer storageId={displayStudent.paymentProofStorageId} />
                )}

              <div className="rounded-2xl border border-card-border bg-card/60 p-4">
                <StudentPaymentHistory
                  studentId={displayStudent._id as Id<"members">}
                  limit={5}
                  showTitle
                />
              </div>
            </div>
          )}

          {displayStudent && (
            <SheetFooter className="flex-col sm:flex-col gap-2 pt-4 border-t border-card-border">
              <Button asChild className="w-full btn-primary-glow bg-primary hover:bg-primary/90">
                <Link href={MEMBERS_ROUTES.aluno(displayStudent._id, referenceMonth)}>
                  <ExternalLink className="w-4 h-4 mr-2" />
                  Ver perfil completo
                </Link>
              </Button>
              <div className="flex gap-2 w-full">
                <Button variant="outline" className="flex-1 border-card-border" asChild>
                  <Link href={MEMBERS_ROUTES.alunoEdit(displayStudent._id)}>
                    <Edit className="w-4 h-4 mr-2" />
                    Editar
                  </Link>
                </Button>
                {whatsappUrl && (
                  <Button
                    variant="outline"
                    className="flex-1 border-green-500/40 text-green-500"
                    asChild
                  >
                    <a href={whatsappUrl} target="_blank" rel="noopener noreferrer">
                      <MessageCircle className="w-4 h-4 mr-2" />
                      Cobrar
                    </a>
                  </Button>
                )}
              </div>
            </SheetFooter>
          )}
        </SheetContent>
      </Sheet>
    </>
  );
}
