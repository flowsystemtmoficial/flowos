import { useEffect, useMemo, useState, type ReactNode } from "react";
import { FormPageActions } from "@/components/layout/FormPageActions";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { useToast } from "@/hooks/use-toast";
import { BirthDateInput } from "@/components/ui/BirthDateInput";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { getPackSessionMinDate } from "@/lib/calendar-date";
import { cn } from "@/lib/utils";
import {
  AlertCircle,
  CalendarDays,
  CheckCircle2,
  CreditCard,
  Loader2,
  Plus,
  Save,
  ShieldAlert,
  Tag,
  Trash2,
  Zap,
} from "lucide-react";

const DEFAULT_STUDENT_PASSWORD = "aluno123";

const fieldLabelClass = "text-xs font-semibold uppercase tracking-wide text-muted-foreground";

const validateEmail = (email: string) =>
  String(email)
    .toLowerCase()
    .match(
      /^(([^<>()[\]\\.,;:\s@"]+(\.[^<>()[\]\\.,;:\s@"]+)*)|(".+"))@((\[[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\])|(([a-zA-Z\-0-9]+\.)+[a-zA-Z]{2,}))$/,
    );

function FormSection({
  title,
  children,
  className,
}: {
  title: string;
  children: ReactNode;
  className?: string;
}) {
  return (
    <section
      className={cn(
        "rounded-2xl border border-card-border bg-card/60 p-5 sm:p-6 shadow-card space-y-4",
        className,
      )}
    >
      <h2 className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
        {title}
      </h2>
      {children}
    </section>
  );
}

export type StudentFormRecord = {
  _id: Id<"members">;
  name: string;
  email?: string;
  phone?: string;
  birthDate?: string;
  guardianName?: string;
  guardianPhone?: string;
  categoryId?: Id<"categories">;
  planId?: Id<"plans">;
  monthlyAmount: number;
  discountAmount: number;
  dueDay: number;
  studentStatus: "active" | "paused" | "inactive";
  paymentStatus: "paid" | "pending" | "late";
  dailySessionDates?: string[];
};

export type StudentFormBodyProps = {
  student?: StudentFormRecord | null;
  isNew: boolean;
  defaultPlanType?: "monthly" | "daily";
  cancelHref: string;
  formResetKey?: string;
  enrollmentPreset?: {
    categoryId: string;
    planId: string;
    monthlyAmount: number;
  } | null;
  onSaved: (memberId: Id<"members">) => void;
  onCreated?: (
    memberId: Id<"members">,
    studentName: string,
    enrollment?: { categoryId: string; planId: string; monthlyAmount: number },
    paidInCash?: boolean,
  ) => void;
};

export function StudentFormBody({
  student = null,
  isNew,
  defaultPlanType = "monthly",
  cancelHref,
  formResetKey = "default",
  enrollmentPreset = null,
  onSaved,
  onCreated,
}: StudentFormBodyProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const { betaFlags } = useCt();
  const couponsEnabled = betaFlags?.couponsEnabled ?? true;

  const [isSaving, setIsSaving] = useState(false);
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [phone, setPhone] = useState("");
  const [birthDate, setBirthDate] = useState("");
  const [guardianName, setGuardianName] = useState("");
  const [guardianPhone, setGuardianPhone] = useState("");
  const [categoryId, setCategoryId] = useState("");
  const [planId, setPlanId] = useState("");
  const [monthlyAmount, setMonthlyAmount] = useState(100);
  const [discountAmount, setDiscountAmount] = useState(0);
  const [dueDay, setDueDay] = useState(10);
  const [couponCode, setCouponCode] = useState("");
  const [studentStatus, setStudentStatus] = useState<"active" | "paused" | "inactive">("active");
  const [paymentStatus, setPaymentStatus] = useState<"paid" | "pending" | "late">("pending");
  const [sessionDates, setSessionDates] = useState<string[]>(["", ""]);
  const [emailStatus, setEmailStatus] = useState<{
    loading: boolean;
    available: boolean;
    reason?: "already_in_ct" | "limit_reached";
    message?: string;
    existsInOtherCt?: boolean;
  }>({ loading: false, available: true });
  const [hydratedKey, setHydratedKey] = useState<string | null>(null);

  const categories = useQuery(api.categories.listActiveByCT, token ? { token } : "skip");
  const plans = useQuery(api.plans.getPlans, token ? { token } : "skip");

  const checkEmail = useQuery(
    api.members.checkEmailAvailability,
    email && validateEmail(email)
      ? {
          email,
          token,
          excludeMemberId: student?._id,
        }
      : "skip",
  );

  useEffect(() => {
    if (checkEmail === undefined) {
      if (email && validateEmail(email)) {
        setEmailStatus((prev) => ({ ...prev, loading: true }));
      } else {
        setEmailStatus({ loading: false, available: true });
      }
    } else {
      setEmailStatus({
        loading: false,
        available: checkEmail.available,
        reason: checkEmail.reason,
        message: checkEmail.message,
        existsInOtherCt: checkEmail.existsInOtherCt,
      });
    }
  }, [checkEmail, email]);

  const couponPreview = useQuery(
    api.discountCoupons.previewCoupon,
    couponsEnabled && token && couponCode && planId && categoryId
      ? {
          token,
          code: couponCode,
          planId: planId as Id<"plans">,
          categoryId: categoryId as Id<"categories">,
        }
      : "skip",
  );

  const createStudent = useMutation(api.members.createStudent);
  const updateStudent = useMutation(api.members.updateStudent);

  const showGuardianFields = useMemo(() => {
    if (!birthDate) return false;
    try {
      const birth = new Date(birthDate);
      const today = new Date();
      let age = today.getFullYear() - birth.getFullYear();
      const m = today.getMonth() - birth.getMonth();
      if (m < 0 || (m === 0 && today.getDate() < birth.getDate())) {
        age--;
      }
      return age < 18;
    } catch {
      return false;
    }
  }, [birthDate]);

  const selectedPlan = plans?.find((p) => p._id === planId);
  const isDailyPlan = selectedPlan?.type === "daily";

  const cleanedSessionDates = useMemo(
    () => sessionDates.map((d) => d.trim()).filter(Boolean),
    [sessionDates],
  );

  const dailyTotalAmount = useMemo(() => {
    if (!isDailyPlan || !selectedPlan) return 0;
    return cleanedSessionDates.length * selectedPlan.amount;
  }, [isDailyPlan, selectedPlan, cleanedSessionDates.length]);

  const baseAmount = isDailyPlan ? dailyTotalAmount : monthlyAmount;
  const couponDiscount = (couponPreview?.valid && couponPreview.discountAmount) || 0;
  const finalAmount = Math.max(0, baseAmount - discountAmount - couponDiscount);
  const minSessionDate = getPackSessionMinDate();

  useEffect(() => {
    const key = student?._id ?? `new-${formResetKey}`;
    if (hydratedKey === key) return;

    if (student) {
      setName(student.name);
      setEmail(student.email || "");
      setEmailStatus({ loading: false, available: true });
      setPhone(student.phone || "");
      setBirthDate(student.birthDate || "");
      setGuardianName(student.guardianName || "");
      setGuardianPhone(student.guardianPhone || "");
      setCategoryId(student.categoryId || "");
      setPlanId(student.planId || "");
      setMonthlyAmount(student.monthlyAmount);
      setDiscountAmount(student.discountAmount);
      setDueDay(student.dueDay);
      setCouponCode("");
      setStudentStatus(student.studentStatus);
      setPaymentStatus(student.paymentStatus);
      setSessionDates(
        student.dailySessionDates && student.dailySessionDates.length >= 2
          ? student.dailySessionDates
          : ["", ""],
      );
      setHydratedKey(key);
      return;
    }

    setName("");
    setEmail("");
    setPhone("");
    setBirthDate("");
    setGuardianName("");
    setGuardianPhone("");
    setCategoryId(enrollmentPreset?.categoryId || categories?.[0]?._id || "");
    const fallbackPlan =
      plans?.find((p) => p._id === enrollmentPreset?.planId) ||
      plans?.find((p) => p.type === defaultPlanType) ||
      plans?.[0];
    setPlanId(enrollmentPreset?.planId || fallbackPlan?._id || "");
    setMonthlyAmount(enrollmentPreset?.monthlyAmount ?? fallbackPlan?.amount ?? 100);
    setDiscountAmount(0);
    setDueDay(new Date().getDate());
    setCouponCode("");
    setStudentStatus("active");
    setPaymentStatus("pending");
    setSessionDates(["", ""]);
    setHydratedKey(key);
  }, [student, categories, plans, defaultPlanType, formResetKey, enrollmentPreset, hydratedKey]);

  const handlePlanChange = (value: string) => {
    setPlanId(value);
    const next = plans?.find((p) => p._id === value);
    if (next) {
      setMonthlyAmount(next.amount);
    }
  };

  const addSessionDate = () => {
    if (sessionDates.length >= 12) return;
    setSessionDates((prev) => [...prev, ""]);
  };

  const removeSessionDate = (index: number) => {
    if (sessionDates.length <= 2) return;
    setSessionDates((prev) => prev.filter((_, i) => i !== index));
  };

  const updateSessionDate = (index: number, value: string) => {
    setSessionDates((prev) => prev.map((d, i) => (i === index ? value : d)));
  };

  const validateForm = (): string | null => {
    if (!name.trim()) return "Informe o nome do aluno.";
    if (showGuardianFields && (!guardianName.trim() || !guardianPhone.trim())) {
      return "Aluno menor de idade precisa de responsável.";
    }
    if (email && !validateEmail(email)) return "E-mail inválido.";
    if (email && !emailStatus.available) return emailStatus.message || "E-mail indisponível.";
    if (!categoryId) return "Escolha uma turma.";
    if (!planId) return "Escolha um plano.";
    if (isDailyPlan) {
      if (cleanedSessionDates.length < 2) {
        return "Selecione pelo menos 2 datas de aula para o pacote diário.";
      }
      if (cleanedSessionDates.length > 12) {
        return "O pacote diário permite no máximo 12 datas.";
      }
    }
    return null;
  };

  const handleSave = async (payInCash = false) => {
    if (!token) return;
    const error = validateForm();
    if (error) {
      toast({ variant: "destructive", title: "Atenção", description: error });
      return;
    }

    setIsSaving(true);
    const effectiveDueDay = payInCash ? new Date().getDate() : dueDay;
    const baseData = {
      name: name.trim(),
      email: email.trim() || undefined,
      phone: phone.trim(),
      birthDate,
      guardianName: showGuardianFields ? guardianName.trim() : undefined,
      guardianPhone: showGuardianFields ? guardianPhone.trim() : undefined,
      categoryId: categoryId as Id<"categories">,
      planId: planId as Id<"plans">,
      monthlyAmount: isDailyPlan ? dailyTotalAmount : monthlyAmount,
      discountAmount: discountAmount + couponDiscount,
      dueDay: effectiveDueDay,
      studentStatus,
      paymentStatus: (payInCash ? "paid" : paymentStatus) as "paid" | "pending" | "late",
    };

    try {
      if (student) {
        await updateStudent({ token, id: student._id, ...baseData });
        toast({
          title: "Aluno atualizado",
          description: `Os dados de ${name.trim()} foram salvos.`,
        });
        onSaved(student._id);
      } else {
        const newId = await createStudent({
          token,
          ...baseData,
          paymentMethod: payInCash ? "cash" : undefined,
          password: email.trim() ? DEFAULT_STUDENT_PASSWORD : undefined,
          sessionDates: isDailyPlan ? cleanedSessionDates : undefined,
        });
        if (onCreated) {
          onCreated(
            newId,
            name.trim(),
            {
              categoryId,
              planId,
              monthlyAmount: isDailyPlan ? dailyTotalAmount : monthlyAmount,
            },
            payInCash,
          );
        } else {
          onSaved(newId);
        }
      }
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Não foi possível salvar o aluno.";
      toast({ variant: "destructive", title: "Erro ao salvar", description: message });
    } finally {
      setIsSaving(false);
    }
  };

  return (
    <>
      <div className="space-y-4">
        <FormSection title="Identificação">
          <div className="space-y-2">
            <Label htmlFor="student-name" className={fieldLabelClass}>
              Nome do aluno
            </Label>
            <Input
              id="student-name"
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="Nome completo"
              className="h-11 bg-card border-card-border"
            />
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div className="space-y-2">
              <Label htmlFor="student-phone" className={fieldLabelClass}>
                WhatsApp
              </Label>
              <Input
                id="student-phone"
                value={phone}
                onChange={(e) => setPhone(e.target.value)}
                placeholder="(00) 0 0000-0000"
                className="h-11 bg-card border-card-border"
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="student-birth" className={fieldLabelClass}>
                Nascimento
              </Label>
              <BirthDateInput
                id="student-birth"
                value={birthDate}
                onChange={setBirthDate}
                inputClassName="h-11 bg-card border-card-border"
              />
            </div>
          </div>
          <div className="space-y-2">
            <div className="flex items-center justify-between gap-2">
              <Label htmlFor="student-email" className={fieldLabelClass}>
                E-mail
              </Label>
              <span className="text-[10px] text-muted-foreground">
                Opcional — só se o aluno usar o portal
              </span>
            </div>
            <Input
              id="student-email"
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="Deixe em branco se o aluno não tem e-mail"
              className={cn(
                "h-11 bg-card border-card-border",
                email && !emailStatus.available && !emailStatus.loading && "border-red-500/50",
                email &&
                  emailStatus.available &&
                  emailStatus.existsInOtherCt &&
                  !emailStatus.loading &&
                  "border-blue-500/50",
              )}
            />
            {emailStatus.loading && (
              <p className="text-xs text-muted-foreground flex items-center gap-1">
                <Loader2 className="w-3 h-3 animate-spin" /> Verificando e-mail...
              </p>
            )}
            {email && !emailStatus.available && !emailStatus.loading && (
              <p className="text-xs text-red-500 flex items-center gap-1">
                <AlertCircle className="w-3 h-3" /> {emailStatus.message}
              </p>
            )}
            {email &&
              emailStatus.available &&
              emailStatus.existsInOtherCt &&
              !emailStatus.loading && (
                <p className="text-xs text-blue-500 flex items-center gap-1">
                  <CheckCircle2 className="w-3 h-3" /> E-mail já cadastrado em outro Unidade.
                  Prosseguindo com a nova matrícula.
                </p>
              )}
          </div>
        </FormSection>

        {showGuardianFields && (
          <FormSection title="Responsável legal">
            <div className="flex items-center gap-2 text-orange-500 mb-1">
              <ShieldAlert className="w-4 h-4" />
              <span className="text-xs font-medium">Aluno menor de 18 anos</span>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div className="space-y-2">
                <Label htmlFor="guardian-name" className={fieldLabelClass}>
                  Nome do responsável
                </Label>
                <Input
                  id="guardian-name"
                  value={guardianName}
                  onChange={(e) => setGuardianName(e.target.value)}
                  placeholder="Nome do pai/mãe"
                  className="h-11 bg-card border-card-border"
                />
              </div>
              <div className="space-y-2">
                <Label htmlFor="guardian-phone" className={fieldLabelClass}>
                  WhatsApp do responsável
                </Label>
                <Input
                  id="guardian-phone"
                  value={guardianPhone}
                  onChange={(e) => setGuardianPhone(e.target.value)}
                  placeholder="(00) 0 0000-0000"
                  className="h-11 bg-card border-card-border"
                />
              </div>
            </div>
          </FormSection>
        )}

        <FormSection title="Matrícula">
          <div className="space-y-2">
            <Label className={fieldLabelClass}>Turma</Label>
            <Select value={categoryId} onValueChange={setCategoryId}>
              <SelectTrigger className="h-11 bg-card border-card-border">
                <SelectValue placeholder="Escolha a turma" />
              </SelectTrigger>
              <SelectContent>
                {(categories || []).map((cat) => (
                  <SelectItem key={cat._id} value={cat._id}>
                    {cat.name}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>
          <div className="space-y-2">
            <Label className={fieldLabelClass}>Plano</Label>
            <div className="grid grid-cols-1 gap-2">
              {(plans || []).map((plan) => (
                <button
                  key={plan._id}
                  type="button"
                  onClick={() => handlePlanChange(plan._id)}
                  className={cn(
                    "flex items-center justify-between p-4 rounded-xl border transition-all text-left",
                    planId === plan._id
                      ? "bg-orange-500 border-orange-600 text-white"
                      : "bg-card border-card-border hover:border-orange-500/30",
                  )}
                >
                  <div>
                    <p className="text-sm font-semibold">{plan.name}</p>
                    <p
                      className={cn(
                        "text-xs mt-0.5",
                        planId === plan._id ? "text-white/80" : "text-muted-foreground",
                      )}
                    >
                      {plan.type === "daily" ? "Pagamento por aula" : "Mensalidade"}
                    </p>
                  </div>
                  <p
                    className={cn(
                      "text-lg font-bold",
                      planId === plan._id ? "text-white" : "text-orange-500",
                    )}
                  >
                    R$ {plan.amount}
                    {plan.type === "daily" && (
                      <span className="text-[10px] font-normal block text-right">/ aula</span>
                    )}
                  </p>
                </button>
              ))}
              {(plans?.length ?? 0) === 0 && (
                <p className="text-sm text-muted-foreground">
                  Nenhum plano cadastrado. Crie um plano em Configurações antes de matricular.
                </p>
              )}
            </div>
          </div>
        </FormSection>

        {isDailyPlan && (
          <FormSection title="Datas das aulas">
            <div className="flex items-center justify-between text-sm text-muted-foreground">
              <span className="flex items-center gap-2">
                <CalendarDays className="w-4 h-4 text-orange-500" />
                Pacote diário
              </span>
              <span>{cleanedSessionDates.length}/12 · mín. 2</span>
            </div>
            <div className="space-y-2">
              {sessionDates.map((date, index) => (
                <div key={index} className="flex items-center gap-2">
                  <Input
                    type="date"
                    min={minSessionDate}
                    value={date}
                    onChange={(e) => updateSessionDate(index, e.target.value)}
                    className="h-11 bg-card border-card-border flex-1"
                  />
                  <Button
                    type="button"
                    variant="ghost"
                    size="icon"
                    className="shrink-0 h-11 w-11 text-muted-foreground hover:text-red-400"
                    disabled={sessionDates.length <= 2}
                    onClick={() => removeSessionDate(index)}
                    aria-label="Remover data"
                  >
                    <Trash2 className="h-4 w-4" />
                  </Button>
                </div>
              ))}
              {sessionDates.length < 12 && (
                <Button
                  type="button"
                  variant="outline"
                  size="sm"
                  className="w-full h-10 border-card-border"
                  onClick={addSessionDate}
                >
                  <Plus className="h-4 w-4 mr-2" />
                  Adicionar data
                </Button>
              )}
            </div>
            <div className="flex items-center justify-between pt-2 border-t border-card-border">
              <span className={fieldLabelClass}>Total do pacote</span>
              <span className="text-lg font-bold text-orange-500">R$ {dailyTotalAmount}</span>
            </div>
          </FormSection>
        )}

        {!isDailyPlan && (
          <FormSection title="Financeiro">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div className="space-y-2">
                <Label htmlFor="student-due-day" className={fieldLabelClass}>
                  Dia do vencimento
                </Label>
                <Input
                  id="student-due-day"
                  type="number"
                  min={1}
                  max={31}
                  value={dueDay}
                  onChange={(e) => setDueDay(Number(e.target.value))}
                  className="h-11 bg-card border-card-border"
                />
              </div>
              <div className="space-y-2">
                <Label htmlFor="student-discount" className={fieldLabelClass}>
                  Desconto (R$)
                </Label>
                <Input
                  id="student-discount"
                  type="number"
                  min={0}
                  value={discountAmount}
                  onChange={(e) => setDiscountAmount(Number(e.target.value))}
                  className="h-11 bg-card border-card-border"
                />
              </div>
            </div>
            {couponsEnabled && (
              <div className="space-y-2">
                <Label htmlFor="student-coupon" className={fieldLabelClass}>
                  Cupom promocional
                </Label>
                <div className="relative">
                  <Input
                    id="student-coupon"
                    value={couponCode}
                    onChange={(e) => setCouponCode(e.target.value.toUpperCase())}
                    placeholder="CÓDIGO"
                    className="h-11 bg-card border-card-border uppercase"
                  />
                  {couponPreview && couponCode && (
                    <div className="absolute right-3 top-1/2 -translate-y-1/2">
                      {couponPreview.valid ? (
                        <span className="text-[10px] font-bold text-green-500 bg-green-500/10 px-2 py-1 rounded-full">
                          - R$ {couponPreview.discountAmount}
                        </span>
                      ) : (
                        <span className="text-[10px] font-bold text-red-500 bg-red-500/10 px-2 py-1 rounded-full">
                          INVÁLIDO
                        </span>
                      )}
                    </div>
                  )}
                </div>
              </div>
            )}
          </FormSection>
        )}

        <div className="flex items-center justify-between rounded-2xl border border-card-border bg-card/60 px-5 py-4">
          <div className="flex items-center gap-2 text-muted-foreground">
            <CreditCard className="w-4 h-4" />
            <span className={fieldLabelClass}>Total a cobrar</span>
          </div>
          <span className="text-xl font-bold text-orange-500">R$ {finalAmount}</span>
        </div>

        <FormPageActions
          cancelHref={cancelHref}
          onSubmit={() => void handleSave(false)}
          isSaving={isSaving}
          submitLabel={isNew ? "Finalizar matrícula" : "Salvar"}
          submitIcon={!isNew ? <Save className="w-4 h-4 mr-2" /> : undefined}
          secondaryAction={
            isNew && !isDailyPlan
              ? {
                  label: "Já pago",
                  onClick: () => void handleSave(true),
                }
              : undefined
          }
        />
      </div>
    </>
  );
}
