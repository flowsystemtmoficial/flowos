import { useEffect, useState } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { motion } from "framer-motion";
import { CheckCircle2, ChevronRight, Mail, Phone, Search, User, UserRound } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { MonthlySearchBox } from "@/components/portal/PortalMonthlyCheckoutForm";
import { cn } from "@/lib/utils";

export type StoreBuyerMode = "student" | "external";

export type StoreStudentMatch = {
  studentId: Id<"members">;
  displayName: string;
  categoryLabel?: string;
  studentStatus: string;
};

type StoreCheckoutBuyerProps = {
  ctId: Id<"unidades">;
  primaryColor: string;
  buyerName: string;
  buyerEmail: string;
  buyerPhone: string;
  onBuyerNameChange: (v: string) => void;
  onBuyerEmailChange: (v: string) => void;
  onBuyerPhoneChange: (v: string) => void;
  disabled?: boolean;
  initialMode?: StoreBuyerMode;
  showModeTabs?: boolean;
  onBuyerStateChange?: (state: {
    mode: StoreBuyerMode;
    selectedStudent: StoreStudentMatch | null;
  }) => void;
  /** Flat search layout for portal store (no nested card). */
  portalStyle?: boolean;
};

function getInitials(name: string): string {
  return name
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((w) => w[0])
    .join("")
    .toUpperCase();
}

function studentStatusLabel(status: string): string {
  switch (status) {
    case "active":
      return "Ativo";
    case "paused":
      return "Pausado";
    case "inactive":
      return "Inativo";
    default:
      return status;
  }
}

export function StoreCheckoutBuyer({
  ctId,
  primaryColor,
  buyerName,
  buyerEmail,
  buyerPhone,
  onBuyerNameChange,
  onBuyerEmailChange,
  onBuyerPhoneChange,
  disabled,
  initialMode = "student",
  showModeTabs = true,
  onBuyerStateChange,
  portalStyle = false,
}: StoreCheckoutBuyerProps) {
  const [buyerMode, setBuyerMode] = useState<StoreBuyerMode>(initialMode);
  const [searchName, setSearchName] = useState("");
  const [submittedName, setSubmittedName] = useState("");
  const [selectedStudent, setSelectedStudent] = useState<StoreStudentMatch | null>(null);

  useEffect(() => {
    onBuyerStateChange?.({ mode: buyerMode, selectedStudent });
  }, [buyerMode, selectedStudent, onBuyerStateChange]);

  const lookupResult = useQuery(
    api.store.lookupStudentsForStore,
    buyerMode === "student" && submittedName.length >= 2 ? { ctId, name: submittedName } : "skip",
  );

  const switchMode = (mode: StoreBuyerMode) => {
    setBuyerMode(mode);
    setSearchName("");
    setSubmittedName("");
    setSelectedStudent(null);
    onBuyerNameChange("");
    onBuyerEmailChange("");
    onBuyerPhoneChange("");
    onBuyerStateChange?.({ mode, selectedStudent: null });
  };

  const selectStudent = (match: StoreStudentMatch) => {
    setSelectedStudent(match);
    onBuyerNameChange(match.displayName);
    onBuyerEmailChange("");
    onBuyerPhoneChange("");
    onBuyerStateChange?.({ mode: buyerMode, selectedStudent: match });
  };

  const clearStudent = () => {
    setSelectedStudent(null);
    onBuyerNameChange("");
    onBuyerEmailChange("");
    onBuyerPhoneChange("");
    onBuyerStateChange?.({ mode: buyerMode, selectedStudent: null });
  };

  const tabClass = (active: boolean) =>
    cn(
      "rounded-xl px-3 py-2.5 text-sm font-bold transition-all",
      active
        ? "text-foreground shadow-md"
        : "text-muted-foreground hover:bg-white/5 hover:text-foreground",
    );

  const tabStyle = (active: boolean) =>
    active
      ? {
          background: `linear-gradient(145deg, ${primaryColor}28, ${primaryColor}08)`,
          boxShadow: `inset 0 0 0 1px ${primaryColor}44`,
        }
      : undefined;

  const inputClass = portalStyle
    ? "h-12 rounded-2xl border-white/10 bg-background/50 shadow-inner"
    : undefined;

  const buyerFields = (
    <div className="grid grid-cols-1 gap-4">
      <div className="space-y-2">
        <label className="text-[10px] font-bold uppercase tracking-[0.18em] text-muted-foreground inline-flex items-center gap-2">
          <User className="h-3.5 w-3.5" />
          Nome
        </label>
        <Input
          value={buyerName}
          onChange={(e) => onBuyerNameChange(e.target.value)}
          placeholder="Seu nome completo"
          disabled={disabled || (buyerMode === "student" && selectedStudent != null)}
          className={inputClass}
        />
      </div>
      <div className="space-y-2">
        <label className="text-[10px] font-bold uppercase tracking-[0.18em] text-muted-foreground inline-flex items-center gap-2">
          <Mail className="h-3.5 w-3.5" />
          Email
        </label>
        <Input
          value={buyerEmail}
          onChange={(e) => onBuyerEmailChange(e.target.value)}
          placeholder="seu@email.com"
          disabled={disabled}
          className={inputClass}
        />
      </div>
      <div className="space-y-2">
        <label className="text-[10px] font-bold uppercase tracking-[0.18em] text-muted-foreground inline-flex items-center gap-2">
          <Phone className="h-3.5 w-3.5" />
          Telefone
        </label>
        <Input
          value={buyerPhone}
          onChange={(e) => onBuyerPhoneChange(e.target.value)}
          placeholder="(11) 99999-9999"
          disabled={disabled}
          className={inputClass}
        />
      </div>
    </div>
  );

  return (
    <div className="space-y-4">
      {showModeTabs && (
        <div className="grid grid-cols-2 gap-2 rounded-2xl border border-white/10 bg-background/30 p-1.5">
          <button
            type="button"
            onClick={() => switchMode("student")}
            className={tabClass(buyerMode === "student")}
            style={tabStyle(buyerMode === "student")}
            disabled={disabled}
          >
            <span className="inline-flex items-center justify-center gap-1.5">
              <User className="h-4 w-4" />
              Aluno
            </span>
          </button>
          <button
            type="button"
            onClick={() => switchMode("external")}
            className={tabClass(buyerMode === "external")}
            style={tabStyle(buyerMode === "external")}
            disabled={disabled}
          >
            <span className="inline-flex items-center justify-center gap-1.5">
              <UserRound className="h-4 w-4" />
              Cliente externo
            </span>
          </button>
        </div>
      )}

      {buyerMode === "student" ? (
        <div className="space-y-4">
          {!selectedStudent ? (
            <>
              <MonthlySearchBox
                searchName={searchName}
                onSearchNameChange={setSearchName}
                onSearch={() => setSubmittedName(searchName.trim())}
                primaryColor={primaryColor}
                disabled={disabled}
                variant={portalStyle ? "flat" : "card"}
              />

              {submittedName && lookupResult === undefined && (
                <div className="flex items-center justify-center gap-2 rounded-2xl border border-white/8 bg-background/20 py-6">
                  <Search className="h-5 w-5 animate-pulse text-muted-foreground" />
                  <span className="text-sm text-muted-foreground">Buscando…</span>
                </div>
              )}

              {submittedName && lookupResult?.error === "name_too_short" && (
                <p className="text-center text-sm text-muted-foreground">
                  Digite pelo menos 2 caracteres para buscar.
                </p>
              )}

              {submittedName &&
                lookupResult?.error === null &&
                lookupResult.matches.length === 0 && (
                  <div className="rounded-2xl border border-dashed border-white/15 bg-background/20 p-5 text-center">
                    <p className="text-sm font-semibold">Não encontramos esse nome</p>
                    <p className="mt-1 text-sm text-muted-foreground">
                      {showModeTabs
                        ? "Confira a grafia ou use a aba Cliente externo."
                        : "Confira a grafia ou volte e escolha Sou cliente se não for aluno."}
                    </p>
                    {showModeTabs && (
                      <Button
                        type="button"
                        variant="outline"
                        className="mt-3 rounded-xl"
                        onClick={() => switchMode("external")}
                      >
                        Sou cliente externo
                      </Button>
                    )}
                  </div>
                )}

              {submittedName && lookupResult?.error === null && lookupResult.matches.length > 0 && (
                <div className="space-y-3">
                  <p className="text-[10px] font-bold uppercase tracking-[0.2em] text-muted-foreground">
                    Selecione seu nome
                  </p>
                  {lookupResult.matches.map((match, index) => (
                    <motion.button
                      key={match.studentId}
                      type="button"
                      initial={{ opacity: 0, y: 8 }}
                      animate={{ opacity: 1, y: 0 }}
                      transition={{ delay: index * 0.05 }}
                      disabled={disabled}
                      onClick={() => selectStudent(match as StoreStudentMatch)}
                      className={cn(
                        "group flex w-full items-center gap-3 rounded-2xl border p-4 text-left transition-all active:scale-[0.99] disabled:opacity-50",
                        portalStyle
                          ? "border-white/10 bg-background/30 hover:border-white/20 hover:bg-background/45"
                          : "border-white/10 bg-background/40 hover:border-white/20 hover:bg-background/55",
                      )}
                    >
                      <span
                        className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl text-sm font-black"
                        style={{
                          background: `${primaryColor}22`,
                          color: primaryColor,
                        }}
                      >
                        {getInitials(match.displayName)}
                      </span>
                      <div className="min-w-0 flex-1">
                        <p className="font-semibold leading-tight">{match.displayName}</p>
                        {match.categoryLabel && (
                          <p className="mt-0.5 text-xs text-muted-foreground">
                            {match.categoryLabel}
                          </p>
                        )}
                      </div>
                      <div className="flex shrink-0 flex-col items-end gap-1">
                        <span className="rounded-full border border-white/15 bg-background/40 px-2 py-0.5 text-[10px] font-bold uppercase text-muted-foreground">
                          {studentStatusLabel(match.studentStatus)}
                        </span>
                        <ChevronRight className="h-4 w-4 text-muted-foreground" />
                      </div>
                    </motion.button>
                  ))}
                </div>
              )}
            </>
          ) : (
            <div
              className="flex items-center gap-3 rounded-2xl border p-4"
              style={{
                borderColor: `${primaryColor}55`,
                background: `linear-gradient(145deg, ${primaryColor}20, transparent)`,
                boxShadow: `inset 0 0 0 1px ${primaryColor}18`,
              }}
            >
              <CheckCircle2 className="h-5 w-5 shrink-0" style={{ color: primaryColor }} />
              <div className="min-w-0 flex-1">
                <p className="text-sm font-bold">{selectedStudent.displayName}</p>
                {selectedStudent.categoryLabel && (
                  <p className="text-xs text-muted-foreground">{selectedStudent.categoryLabel}</p>
                )}
              </div>
              <Button
                type="button"
                variant="ghost"
                size="sm"
                className="shrink-0 text-xs"
                onClick={clearStudent}
                disabled={disabled}
              >
                Trocar
              </Button>
            </div>
          )}
        </div>
      ) : (
        <div className="space-y-4">
          {portalStyle ? (
            <p className="text-sm leading-relaxed text-muted-foreground">
              Preencha seus dados para retirada e pagamento na academia.
            </p>
          ) : (
            <p className="text-sm text-muted-foreground leading-relaxed">
              Não é aluno da academia? Preencha seus dados para retirada e pagamento.
            </p>
          )}
          {buyerFields}
        </div>
      )}
    </div>
  );
}
