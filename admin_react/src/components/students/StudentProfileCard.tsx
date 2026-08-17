import { useState, type ComponentType } from "react";
import type { Id } from "@convex/_generated/dataModel";
import { Calendar, CreditCard, Mail, Phone, Tag, User, FileText, Copy, Check } from "lucide-react";
import { formatCurrency } from "@/lib/utils";
import { formatBirthDate, formatDueDate } from "@/lib/studentFormatters";
import { StudentAvatar } from "./studentAvatar";
import { StudentPhotoUpload } from "./StudentPhotoUpload";
import {
  PartnershipStatusBadge,
  PaymentStatusBadge,
  PlanTypeBadge,
  StudentStatusBadge,
} from "./studentBadges";

export type StudentProfileData = {
  _id: string;
  name: string;
  avatarUrl?: string;
  phone?: string;
  email?: string;
  cpf?: string;
  birthDate?: string;
  studentStatus: "active" | "paused" | "inactive";
  paymentStatus?: "paid" | "pending" | "late";
  partnershipApprovalStatus?: "pending" | "approved" | "rejected";
  cashApprovalStatus?: "pending" | "approved";
  currentPaymentMethod?: string;
  paymentProofStorageId?: string;
  discountAmount?: number;
  planType?: "monthly" | "daily";
  planName?: string;
  categoryName?: string;
  dueDay?: number;
  monthlyDueDate?: string;
  finalAmount: number;
  dailySessionDates?: string[];
  notes?: string;
};

type Props = {
  student: StudentProfileData;
  compact?: boolean;
  /** Exibe badge de pagamento ao lado do nome (desligado na listagem / preview). */
  showPaymentStatus?: boolean;
  /** Exibe badges Ativo e Mensal/Diária ao lado do nome. */
  showIdentityBadges?: boolean;
  /** Oculta o título no desktop quando já existe no header da página. */
  hideTitleOnLargeScreens?: boolean;
  /** Permite adicionar ou alterar a foto diretamente no perfil. */
  allowPhotoUpload?: boolean;
  uploadToken?: string;
};

function InfoField({
  label,
  value,
  icon: Icon,
  copyable = false,
}: {
  label: string;
  value?: string | number | null;
  icon?: ComponentType<{ className?: string }>;
  copyable?: boolean;
}) {
  const [copied, setCopied] = useState(false);

  if (value === undefined || value === null || value === "") return null;

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(String(value));
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch (err) {
      console.error("Failed to copy text: ", err);
    }
  };

  return (
    <div className="flex flex-col gap-1 min-w-0">
      <span className="text-[10px] text-muted-foreground font-bold uppercase tracking-wider">
        {label}
      </span>
      <span className="text-sm font-semibold text-foreground flex items-center gap-1.5 min-w-0 break-words">
        {Icon && <Icon className="w-3.5 h-3.5 text-orange-500 shrink-0 mt-0.5" />}
        <span className="min-w-0 break-words">{value}</span>
        {copyable && (
          <button
            type="button"
            onClick={handleCopy}
            className="p-0.5 rounded hover:bg-muted text-muted-foreground hover:text-foreground transition-colors shrink-0 ml-1 inline-flex items-center justify-center"
            title="Copiar número"
          >
            {copied ? (
              <Check className="w-3 h-3 text-green-500 animate-in fade-in zoom-in-50 duration-200" />
            ) : (
              <Copy className="w-3 h-3" />
            )}
          </button>
        )}
      </span>
    </div>
  );
}

export function StudentProfileCard({
  student,
  compact = false,
  showPaymentStatus = true,
  showIdentityBadges = true,
  hideTitleOnLargeScreens = false,
  allowPhotoUpload = false,
  uploadToken,
}: Props) {
  const padding = compact ? "p-5" : "px-5 pt-5 pb-8 md:p-8";
  const avatarSize = compact ? "sm" : "lg";
  const isPartnership =
    student.partnershipApprovalStatus === "pending" ||
    student.partnershipApprovalStatus === "approved";
  const monthlyFeeLabel = isPartnership ? "Isenta (parceria)" : formatCurrency(student.finalAmount);

  return (
    <div
      className={`flex flex-col w-full min-w-0 ${compact ? "gap-4" : "md:flex-row items-center gap-8"} bg-card border border-card-border ${padding} rounded-2xl relative overflow-hidden shadow-card`}
    >
      {!compact && (
        <div className="absolute top-0 right-0 p-8 opacity-5 pointer-events-none">
          <User className="w-32 h-32 text-white" />
        </div>
      )}

      <div
        className={`flex min-w-0 ${compact ? "items-center gap-4" : "flex-col md:flex-row items-center gap-6 md:gap-8"} w-full`}
      >
        {allowPhotoUpload && uploadToken ? (
          <StudentPhotoUpload
            studentId={student._id as Id<"members">}
            name={student.name}
            avatarUrl={student.avatarUrl}
            token={uploadToken}
            size={avatarSize === "sm" ? "sm" : "lg"}
          />
        ) : (
          <StudentAvatar
            id={student._id}
            name={student.name}
            avatarUrl={student.avatarUrl}
            size={avatarSize}
          />
        )}

        <div className={`flex-1 min-w-0 ${compact ? "" : "text-center md:text-left"}`}>
          <div
            className={`flex flex-wrap items-center gap-2 mb-2 ${compact ? "" : "justify-center md:justify-start"}`}
          >
            <h2
              className={`font-bold text-foreground min-w-0 break-words ${compact ? "text-base leading-snug" : "text-xl sm:text-2xl md:text-3xl font-black"} ${hideTitleOnLargeScreens ? "lg:hidden" : ""}`}
            >
              {student.name}
            </h2>
            {showIdentityBadges && (
              <>
                <StudentStatusBadge status={student.studentStatus} />
                {student.planType && <PlanTypeBadge planType={student.planType} />}
                {isPartnership && (
                  <PartnershipStatusBadge status={student.partnershipApprovalStatus!} />
                )}
              </>
            )}
            {showPaymentStatus && student.paymentStatus && (
              <PaymentStatusBadge status={student.paymentStatus} />
            )}
          </div>

          {student.partnershipApprovalStatus === "pending" && (
            <p className="text-xs text-muted-foreground mb-1">Aguardando validação do Unidade</p>
          )}

          <div
            className={`grid gap-x-4 gap-y-5 mt-4 w-full min-w-0 ${
              compact ? "grid-cols-2" : "grid-cols-2 lg:grid-cols-3"
            }`}
          >
            <InfoField label="Telefone" value={student.phone} icon={Phone} copyable />
            <InfoField label="E-mail" value={student.email} icon={Mail} />
            <InfoField label="CPF" value={student.cpf} icon={FileText} />
            <InfoField
              label="Data de nascimento"
              value={formatBirthDate(student.birthDate)}
              icon={Calendar}
            />
            <InfoField label="Turma" value={student.categoryName || "—"} icon={Tag} />
            <InfoField label="Plano" value={student.planName} icon={CreditCard} />
            {student.planType === "monthly" && (
              <>
                <InfoField
                  label="Vencimento"
                  value={
                    student.monthlyDueDate
                      ? formatDueDate(student.monthlyDueDate)
                      : student.dueDay
                        ? `Todo dia ${student.dueDay}`
                        : undefined
                  }
                  icon={Calendar}
                />
                <InfoField label="Mensalidade" value={monthlyFeeLabel} icon={CreditCard} />
              </>
            )}
            {student.planType === "daily" && (
              <InfoField
                label="Valor do pacote"
                value={formatCurrency(student.finalAmount)}
                icon={CreditCard}
              />
            )}
          </div>

          {student.planType === "daily" && (student.dailySessionDates?.length ?? 0) > 0 && (
            <div className="mt-4">
              <span className="text-[10px] text-muted-foreground font-bold uppercase tracking-wider">
                Datas de treino
              </span>
              <div className="flex flex-wrap gap-2 mt-2">
                {student.dailySessionDates!.map((date) => (
                  <span
                    key={date}
                    className="px-2.5 py-1 rounded-lg bg-violet-500/10 text-violet-300 text-xs font-semibold border border-violet-500/20"
                  >
                    {formatDueDate(date)}
                  </span>
                ))}
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
