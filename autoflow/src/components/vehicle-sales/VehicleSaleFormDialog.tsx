import { useEffect, useState } from "react";
import { useMutation, usePaginatedQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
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
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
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

type VehicleSaleFormDialogProps = {
  vehicleId: Id<"vehicles">;
  defaultTotalAmount?: number;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onSuccess?: () => void;
};

export function VehicleSaleFormDialog({
  vehicleId,
  defaultTotalAmount,
  open,
  onOpenChange,
  onSuccess,
}: VehicleSaleFormDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const createSale = useMutation(api.vehicleSales.create);
  const createClient = useMutation(api.clients.create);

  const { results: clients } = usePaginatedQuery(
    api.clients.list,
    token ? { token } : "skip",
    { initialNumItems: 100 },
  );

  const [clientId, setClientId] = useState<string>("");
  const [totalAmount, setTotalAmount] = useState(
    defaultTotalAmount ? formatBrlCurrencyFromNumber(defaultTotalAmount) : "",
  );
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

  const [newClientName, setNewClientName] = useState("");
  const [newClientPhone, setNewClientPhone] = useState("");
  const [newClientEmail, setNewClientEmail] = useState("");

  const resetForm = () => {
    setClientId("");
    setTotalAmount(defaultTotalAmount ? formatBrlCurrencyFromNumber(defaultTotalAmount) : "");
    setDownPayment("");
    setInstallmentCount("12");
    setInstallmentAmounts([]);
    setNotes("");
    setNewClientName("");
    setNewClientPhone("");
    setNewClientEmail("");
  };

  const handleOpenChange = (next: boolean) => {
    if (!next) resetForm();
    if (next && defaultTotalAmount) {
      setTotalAmount(formatBrlCurrencyFromNumber(defaultTotalAmount));
    }
    onOpenChange(next);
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

  const resolveClientId = async (): Promise<Id<"clients">> => {
    if (clientId) return clientId as Id<"clients">;
    if (!newClientName.trim()) {
      throw new Error("Selecione ou cadastre um cliente.");
    }
    if (!token) throw new Error("Não autenticado.");
    return await createClient({
      token,
      name: newClientName.trim(),
      phone: newClientPhone || undefined,
      email: newClientEmail || undefined,
      type: "buyer",
      pipelineStage: "closed",
    });
  };

  const handleSubmit = async () => {
    if (!token) return;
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
      const resolvedClientId = await resolveClientId();
      await createSale({
        token,
        vehicleId,
        clientId: resolvedClientId,
        totalAmount: total,
        downPayment: down > 0 ? down : undefined,
        installmentCount: count,
        firstDueDate,
        installmentAmounts:
          count > 0 && total - down > 0
            ? installmentAmounts.map(parseBrlCurrencyInput)
            : undefined,
        notes: notes || undefined,
        markVehicleSold: true,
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

  return (
    <Dialog open={open} onOpenChange={handleOpenChange}>
      <DialogContent fullscreenMobile className="max-w-lg">
        <DialogHeader>
          <DialogTitle>Registrar venda</DialogTitle>
        </DialogHeader>

        <Tabs defaultValue="existing">
          <TabsList className="grid w-full grid-cols-2">
            <TabsTrigger value="existing">Cliente existente</TabsTrigger>
            <TabsTrigger value="new">Novo cliente</TabsTrigger>
          </TabsList>

          <TabsContent value="existing" className="space-y-2 mt-4">
            <Label>Cliente</Label>
            <Select value={clientId} onValueChange={setClientId}>
              <SelectTrigger>
                <SelectValue placeholder="Selecione o comprador" />
              </SelectTrigger>
              <SelectContent>
                {(clients ?? []).map((client) => (
                  <SelectItem key={client._id} value={client._id}>
                    {client.name}
                    {client.phone ? ` · ${client.phone}` : ""}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </TabsContent>

          <TabsContent value="new" className="space-y-3 mt-4">
            <div className="space-y-2">
              <Label htmlFor="newClientName">Nome</Label>
              <Input
                id="newClientName"
                value={newClientName}
                onChange={(e) => setNewClientName(e.target.value)}
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="newClientPhone">Telefone</Label>
              <Input
                id="newClientPhone"
                value={newClientPhone}
                onChange={(e) => setNewClientPhone(e.target.value)}
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="newClientEmail">E-mail</Label>
              <Input
                id="newClientEmail"
                type="email"
                value={newClientEmail}
                onChange={(e) => setNewClientEmail(e.target.value)}
              />
            </div>
          </TabsContent>
        </Tabs>

        <div className="space-y-4 pt-2">
          <div className="space-y-2">
            <Label htmlFor="totalAmount">Valor total da venda</Label>
            <Input
              id="totalAmount"
              inputMode="numeric"
              value={totalAmount}
              onChange={(e) => setTotalAmount(formatBrlCurrencyInput(e.target.value))}
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-2">
              <Label htmlFor="downPayment">Entrada</Label>
              <Input
                id="downPayment"
                inputMode="numeric"
                value={downPayment}
                onChange={(e) => setDownPayment(formatBrlCurrencyInput(e.target.value))}
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="installmentCount">Parcelas</Label>
              <Input
                id="installmentCount"
                type="number"
                min={0}
                value={installmentCount}
                onChange={(e) => setInstallmentCount(e.target.value)}
              />
            </div>
          </div>

          <div className="space-y-2">
            <Label htmlFor="firstDueDate">Vencimento da 1ª parcela</Label>
            <Input
              id="firstDueDate"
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
            <Label htmlFor="notes">Observações</Label>
            <Input
              id="notes"
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
            />
          </div>
        </div>

        <DialogFooter>
          <Button variant="outline" onClick={() => handleOpenChange(false)}>
            Cancelar
          </Button>
          <Button onClick={handleSubmit} disabled={saving}>
            {saving ? "Salvando..." : "Registrar venda"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
