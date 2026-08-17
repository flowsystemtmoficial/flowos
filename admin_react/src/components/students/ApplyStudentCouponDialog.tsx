import { useEffect, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Loader2, Tag, Zap } from "lucide-react";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { formatCurrency } from "@/lib/utils";

type Props = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  token: string;
  studentId: Id<"members">;
  studentName: string;
  onApplied?: () => void;
};

export function ApplyStudentCouponDialog({
  open,
  onOpenChange,
  token,
  studentId,
  studentName,
  onApplied,
}: Props) {
  const applyCoupon = useMutation(api.members.applyCouponToStudent);
  const [couponCode, setCouponCode] = useState("");
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const trimmedCode = couponCode.trim();

  const preview = useQuery(
    api.discountCoupons.previewCouponForStudent,
    open && token && trimmedCode ? { token, studentId, code: trimmedCode } : "skip",
  );

  useEffect(() => {
    if (open) {
      setCouponCode("");
      setError(null);
      setSaving(false);
    }
  }, [open, studentId]);

  const handleApply = async () => {
    if (!trimmedCode) {
      setError("Informe o código do cupom.");
      return;
    }
    if (!preview?.valid) {
      setError(preview?.reason ?? "Cupom inválido.");
      return;
    }

    setSaving(true);
    setError(null);
    try {
      await applyCoupon({ token, studentId, couponCode: trimmedCode });
      onApplied?.();
      onOpenChange(false);
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : "Não foi possível aplicar o cupom.");
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="bg-card border-card-border text-foreground sm:max-w-md">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2 text-lg">
            <Tag className="h-5 w-5 text-orange-500" />
            Aplicar cupom
          </DialogTitle>
          <DialogDescription className="text-muted-foreground">
            Aplique um cupom promocional na mensalidade de{" "}
            <span className="font-medium text-foreground">{studentName}</span>.
          </DialogDescription>
        </DialogHeader>

        <div className="space-y-4 py-2">
          <div className="space-y-2">
            <Label
              htmlFor="student-coupon-code"
              className="text-[10px] font-black uppercase tracking-[0.15em] text-muted-foreground flex items-center gap-2"
            >
              <Zap className="w-3 h-3" />
              Código do cupom
            </Label>
            <div className="relative">
              <Input
                id="student-coupon-code"
                value={couponCode}
                onChange={(e) => {
                  setCouponCode(e.target.value.toUpperCase());
                  setError(null);
                }}
                placeholder="CÓDIGO"
                className="h-12 bg-background border-card-border font-bold uppercase tracking-wide pr-28"
                autoComplete="off"
              />
              {trimmedCode && preview && (
                <div className="absolute right-3 top-1/2 -translate-y-1/2">
                  {preview.valid ? (
                    <span className="text-[10px] font-black text-green-500 bg-green-500/10 px-2.5 py-1 rounded-full border border-green-500/20">
                      - {formatCurrency(preview.discountAmount)}
                    </span>
                  ) : (
                    <span className="text-[10px] font-black text-red-500 bg-red-500/10 px-2.5 py-1 rounded-full border border-red-500/20">
                      INVÁLIDO
                    </span>
                  )}
                </div>
              )}
            </div>
            {trimmedCode && preview && !preview.valid && (
              <p className="text-xs text-red-400">{preview.reason}</p>
            )}
          </div>

          {preview?.valid && (
            <div className="rounded-xl border border-card-border bg-muted/30 px-4 py-3 space-y-2 text-sm">
              <div className="flex items-center justify-between">
                <span className="text-muted-foreground">Valor base</span>
                <span>{formatCurrency(preview.originalAmount)}</span>
              </div>
              <div className="flex items-center justify-between text-green-500">
                <span>Desconto</span>
                <span>- {formatCurrency(preview.discountAmount)}</span>
              </div>
              <div className="flex items-center justify-between font-semibold border-t border-card-border pt-2">
                <span>Novo valor</span>
                <span className="text-orange-500">{formatCurrency(preview.finalAmount)}</span>
              </div>
            </div>
          )}

          {error && <p className="text-sm text-red-400">{error}</p>}
        </div>

        <DialogFooter className="gap-2 sm:gap-0">
          <Button
            type="button"
            variant="ghost"
            onClick={() => onOpenChange(false)}
            disabled={saving}
          >
            Cancelar
          </Button>
          <Button
            type="button"
            onClick={handleApply}
            disabled={saving || !trimmedCode || !preview?.valid}
            className="bg-orange-500 hover:bg-orange-600 text-white"
          >
            {saving ? <Loader2 className="h-4 w-4 animate-spin" /> : "Aplicar cupom"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
