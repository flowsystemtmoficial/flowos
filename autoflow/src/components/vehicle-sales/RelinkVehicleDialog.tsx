import { useState } from "react";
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
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";

type RelinkVehicleDialogProps = {
  saleId: Id<"vehicleSales">;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onSuccess?: () => void;
};

export function RelinkVehicleDialog({
  saleId,
  open,
  onOpenChange,
  onSuccess,
}: RelinkVehicleDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const relinkVehicle = useMutation(api.vehicleSales.relinkVehicle);

  const { results: vehicles } = usePaginatedQuery(
    api.vehicles.list,
    token ? { token } : "skip",
    { initialNumItems: 100 },
  );

  const [vehicleId, setVehicleId] = useState<string>("");
  const [saving, setSaving] = useState(false);

  const handleOpenChange = (next: boolean) => {
    if (!next) setVehicleId("");
    onOpenChange(next);
  };

  const handleSubmit = async () => {
    if (!token || !vehicleId) {
      toast({ title: "Selecione um veículo", variant: "destructive" });
      return;
    }

    setSaving(true);
    try {
      await relinkVehicle({
        token,
        saleId,
        vehicleId: vehicleId as Id<"vehicles">,
      });
      toast({ title: "Veículo vinculado ao contrato" });
      handleOpenChange(false);
      onSuccess?.();
    } catch (e) {
      toast({
        title: "Erro ao vincular veículo",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={handleOpenChange}>
      <DialogContent className="max-w-md">
        <DialogHeader>
          <DialogTitle>Vincular veículo</DialogTitle>
        </DialogHeader>

        <p className="text-sm text-muted-foreground">
          O veículo original deste contrato foi removido. Selecione outro veículo
          para manter o histórico de parcelas.
        </p>

        <div className="space-y-2">
          <Label>Veículo</Label>
          <Select value={vehicleId} onValueChange={setVehicleId}>
            <SelectTrigger>
              <SelectValue placeholder="Selecione o veículo" />
            </SelectTrigger>
            <SelectContent>
              {(vehicles ?? []).map((vehicle) => (
                <SelectItem key={vehicle._id} value={vehicle._id}>
                  {vehicle.name} · {vehicle.plateOrChassis}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>

        <DialogFooter>
          <Button variant="outline" onClick={() => handleOpenChange(false)}>
            Cancelar
          </Button>
          <Button onClick={handleSubmit} disabled={saving || !vehicleId}>
            {saving ? "Vinculando..." : "Vincular"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
