import { useEffect, useState } from "react";
import { useMutation, usePaginatedQuery, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { useTodayIso } from "@/hooks/use-today-iso";
import {
  Dialog,
  DialogContent,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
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
import {
  formatBrlCurrencyFromNumber,
  formatBrlCurrencyInput,
  parseBrlCurrencyInput,
} from "@/lib/currencyInput";
import { installmentAmountsMatchRemaining } from "@/lib/vehicleSales";
import {
  buildEqualInstallmentAmountInputs,
  InstallmentScheduleEditor,
} from "@/components/vehicle-sales/InstallmentScheduleEditor";
import { VEHICLE_STATUS_LABELS } from "@/lib/vehicles";

type ClientVehicleSaleFormDialogProps = {
  clientId: Id<"clients">;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onSuccess?: () => void;
};

export function ClientVehicleSaleFormDialog({
  clientId,
  open,
  onOpenChange,
  onSuccess,
}: ClientVehicleSaleFormDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const today = useTodayIso();
  const createSale = useMutation(api.vehicleSales.create);
  const reassignSaleClient = useMutation(api.vehicleSales.reassignSaleClient);

  const { results: vehicles } = usePaginatedQuery(
    api.vehicles.list,
    token ? { token } : "skip",
    { initialNumItems: 100 },
  );

  const [vehicleId, setVehicleId] = useState<string>("");
  const [totalAmount, setTotalAmount] = useState("");
  const [downPayment, setDownPayment] = useState("");
  const [installmentCount, setInstallmentCount] = useState("12");
  const [firstDueDate, setFirstDueDate] = useState(() => {
    const d = new Date();
    d.setMonth(d.getMonth() + 1);
    return d.toISOString().slice(0, 10);
  });
  const [notes, setNotes] = useState("");
  const [installmentAmounts, setInstallmentAmounts] = useState<string[]>([]);
  const [saving, setSaving] = useState(false);

  const selectedVehicle = (vehicles ?? []).find((item) => item._id === vehicleId);

  const existingSale = useQuery(
    api.vehicleSales.getByVehicle,
    token && vehicleId ? { token, vehicleId: vehicleId as Id<"vehicles">, today } : "skip",
  );

  const isAlreadyLinked =
    existingSale !== undefined &&
    existingSale !== null &&
    existingSale.clientId === clientId;

  const canReassignExistingSale =
    existingSale !== undefined &&
    existingSale !== null &&
    existingSale.clientId !== clientId;

  const resetForm = () => {
    setVehicleId("");
    setTotalAmount("");
    setDownPayment("");
    setInstallmentCount("12");
    setInstallmentAmounts([]);
    setNotes("");
  };

  const handleOpenChange = (next: boolean) => {
    if (!next) resetForm();
    onOpenChange(next);
  };

  const handleVehicleChange = (nextVehicleId: string) => {
    setVehicleId(nextVehicleId);
    const vehicle = (vehicles ?? []).find((item) => item._id === nextVehicleId);
    if (vehicle?.salePrice !== undefined) {
      setTotalAmount(formatBrlCurrencyFromNumber(vehicle.salePrice));
    } else {
      setTotalAmount("");
    }
  };

  const totalParsed = parseBrlCurrencyInput(totalAmount);
  const downParsed = parseBrlCurrencyInput(downPayment);
  const countParsed = Number.parseInt(installmentCount, 10);
  const remaining = Math.max(0, totalParsed - downParsed);

  useEffect(() => {
    if (!Number.isFinite(countParsed) || countParsed <= 0 || remaining <= 0) {
      setInstallmentAmounts([]);
      return;
    }
    setInstallmentAmounts(buildEqualInstallmentAmountInputs(remaining, countParsed));
  }, [totalParsed, downParsed, countParsed, firstDueDate, remaining]);

  const handleReassign = async () => {
    if (!token || !existingSale) return;

    setSaving(true);
    try {
      await reassignSaleClient({
        token,
        saleId: existingSale._id,
        clientId,
      });
      toast({ title: "Contrato vinculado ao cliente" });
      handleOpenChange(false);
      onSuccess?.();
    } catch (e) {
      toast({
        title: "Erro ao vincular contrato",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setSaving(false);
    }
  };

  const handleSubmit = async () => {
    if (!token) return;
    if (!vehicleId) {
      toast({ title: "Selecione um veículo", variant: "destructive" });
      return;
    }

    if (canReassignExistingSale) {
      await handleReassign();
      return;
    }

    if (isAlreadyLinked) {
      toast({
        title: "Contrato já vinculado",
        description: "Este veículo já está associado a este cliente.",
        variant: "destructive",
      });
      return;
    }

    const total = parseBrlCurrencyInput(totalAmount);
    const down = parseBrlCurrencyInput(downPayment);
    const count = Number.parseInt(installmentCount, 10);

    if (total <= 0) {
      toast({ title: "Informe o valor total da venda", variant: "destructive" });
      return;
    }
    if (!Number.isFinite(count) || count < 0) {
      toast({ title: "Número de parcelas inválido", variant: "destructive" });
      return;
    }
    if (total - down > 0 && count === 0) {
      toast({
        title: "Informe o número de parcelas",
        variant: "destructive",
      });
      return;
    }
    if (total - down > 0 && count > 0) {
      const parsedInstallments = installmentAmounts.map(parseBrlCurrencyInput);
      if (!installmentAmountsMatchRemaining(parsedInstallments, total - down)) {
        toast({
          title: "A soma das parcelas deve ser igual ao saldo restante",
          variant: "destructive",
        });
        return;
      }
    }

    setSaving(true);
    try {
      await createSale({
        token,
        vehicleId: vehicleId as Id<"vehicles">,
        clientId,
        totalAmount: total,
        downPayment: down > 0 ? down : undefined,
        installmentCount: count,
        firstDueDate,
        installmentAmounts:
          count > 0 && total - down > 0
            ? installmentAmounts.map(parseBrlCurrencyInput)
            : undefined,
        notes: notes || undefined,
        markVehicleSold: selectedVehicle?.status !== "vendido",
      });
      toast({ title: "Venda registrada com sucesso" });
      handleOpenChange(false);
      onSuccess?.();
    } catch (e) {
      toast({
        title: "Erro ao registrar venda",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setSaving(false);
    }
  };

  const submitLabel = canReassignExistingSale
    ? "Vincular contrato"
    : saving
      ? "Salvando..."
      : "Registrar venda";

  return (
    <Dialog open={open} onOpenChange={handleOpenChange}>
      <DialogContent fullscreenMobile className="max-w-lg">
        <DialogHeader>
          <DialogTitle>Vincular veículo</DialogTitle>
        </DialogHeader>

        <div className="space-y-2">
          <Label>Veículo</Label>
          <Select value={vehicleId} onValueChange={handleVehicleChange}>
            <SelectTrigger>
              <SelectValue placeholder="Selecione o veículo" />
            </SelectTrigger>
            <SelectContent>
              {(vehicles ?? []).map((vehicle) => (
                <SelectItem key={vehicle._id} value={vehicle._id}>
                  {vehicle.name} · {vehicle.plateOrChassis} (
                  {VEHICLE_STATUS_LABELS[vehicle.status]})
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>

        {isAlreadyLinked && (
          <p className="text-sm text-muted-foreground">
            Este veículo já possui um contrato vinculado a este cliente.
          </p>
        )}

        {canReassignExistingSale && existingSale && (
          <p className="text-sm text-muted-foreground">
            Este veículo já possui um contrato (atualmente com{" "}
            <span className="font-medium text-foreground">{existingSale.clientName}</span>
            ). Ao confirmar, o contrato e as parcelas serão vinculados a este cliente.
          </p>
        )}

        {!canReassignExistingSale && !isAlreadyLinked && (
          <div className="space-y-4 pt-2">
            <div className="space-y-2">
              <Label htmlFor="clientTotalAmount">Valor total da venda</Label>
              <Input
                id="clientTotalAmount"
                inputMode="numeric"
                value={totalAmount}
                onChange={(e) => setTotalAmount(formatBrlCurrencyInput(e.target.value))}
              />
            </div>

            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-2">
                <Label htmlFor="clientDownPayment">Entrada</Label>
                <Input
                  id="clientDownPayment"
                  inputMode="numeric"
                  value={downPayment}
                  onChange={(e) => setDownPayment(formatBrlCurrencyInput(e.target.value))}
                />
              </div>
              <div className="space-y-2">
                <Label htmlFor="clientInstallmentCount">Parcelas</Label>
                <Input
                  id="clientInstallmentCount"
                  type="number"
                  min={0}
                  value={installmentCount}
                  onChange={(e) => setInstallmentCount(e.target.value)}
                />
              </div>
            </div>

            <div className="space-y-2">
              <Label htmlFor="clientFirstDueDate">Vencimento da 1ª parcela</Label>
              <Input
                id="clientFirstDueDate"
                type="date"
                value={firstDueDate}
                onChange={(e) => setFirstDueDate(e.target.value)}
              />
            </div>

            <InstallmentScheduleEditor
              remaining={remaining}
              installmentCount={Number.isFinite(countParsed) ? countParsed : 0}
              firstDueDate={firstDueDate}
              amounts={installmentAmounts}
              onAmountsChange={setInstallmentAmounts}
            />

            <div className="space-y-2">
              <Label htmlFor="clientNotes">Observações</Label>
              <Input
                id="clientNotes"
                value={notes}
                onChange={(e) => setNotes(e.target.value)}
              />
            </div>
          </div>
        )}

        <DialogFooter>
          <Button variant="outline" onClick={() => handleOpenChange(false)}>
            Cancelar
          </Button>
          <Button
            onClick={handleSubmit}
            disabled={saving || !vehicleId || isAlreadyLinked}
          >
            {submitLabel}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
