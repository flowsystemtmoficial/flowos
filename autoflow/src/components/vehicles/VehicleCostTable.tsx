import { useMemo, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import {
  Dialog,
  DialogContent,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";
import {
  formatBrlCurrencyInput,
  parseBrlCurrencyInput,
} from "@/lib/currencyInput";
import {
  VEHICLE_COST_CATEGORY_LABELS,
  type VehicleCostCategory,
} from "@/lib/vehicles";
import { Check, Trash2 } from "lucide-react";

type CostItem = {
  _id: Id<"vehicleCostItems">;
  category: VehicleCostCategory;
  description: string;
  amount: number;
};

type VehicleCostTableProps = {
  vehicleId: Id<"vehicles">;
  items: CostItem[];
};

const CATEGORY_ORDER: VehicleCostCategory[] = ["pecas", "custos", "outros"];

type VehicleCostCategoryDialogProps = {
  vehicleId: Id<"vehicles">;
  category: VehicleCostCategory;
  items: CostItem[];
  open: boolean;
  onOpenChange: (open: boolean) => void;
};

function VehicleCostCategoryDialog({
  vehicleId,
  category,
  items,
  open,
  onOpenChange,
}: VehicleCostCategoryDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const { hideValues } = useHideValues();
  const createCost = useMutation(api.vehicleCosts.create);
  const removeCost = useMutation(api.vehicleCosts.remove);
  const [description, setDescription] = useState("");
  const [amount, setAmount] = useState("");
  const [saving, setSaving] = useState(false);

  const categoryItems = useMemo(
    () => items.filter((item) => item.category === category),
    [items, category],
  );
  const subtotal = categoryItems.reduce((sum, item) => sum + item.amount, 0);

  const parsedAmount = parseBrlCurrencyInput(amount);
  const canAdd = Boolean(token && description.trim() && parsedAmount > 0 && !saving);

  const resetForm = () => {
    setDescription("");
    setAmount("");
  };

  const handleOpenChange = (next: boolean) => {
    if (!next) resetForm();
    onOpenChange(next);
  };

  const handleAdd = async () => {
    if (!canAdd) return;
    setSaving(true);
    try {
      await createCost({
        token: token!,
        vehicleId,
        category,
        description: description.trim(),
        amount: parsedAmount,
      });
      resetForm();
      toast({ title: "Custo adicionado" });
    } catch (e) {
      toast({
        title: "Erro",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setSaving(false);
    }
  };

  const handleRemove = async (costItemId: Id<"vehicleCostItems">) => {
    if (!token || !confirm("Remover este custo?")) return;
    try {
      await removeCost({ token, costItemId });
      toast({ title: "Custo removido" });
    } catch (e) {
      toast({
        title: "Erro",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    }
  };

  const handleAddKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === "Enter") {
      e.preventDefault();
      void handleAdd();
    }
  };

  return (
    <Dialog open={open} onOpenChange={handleOpenChange}>
      <DialogContent fullscreenMobile className="max-w-lg">
        <DialogHeader>
          <DialogTitle>
            {VEHICLE_COST_CATEGORY_LABELS[category]} — custos do veículo
          </DialogTitle>
        </DialogHeader>

        <div className="max-w-full overflow-x-auto rounded-xl border">
          <Table className="min-w-[24rem]">
            <TableHeader>
              <TableRow className="bg-muted/40 hover:bg-muted/40">
                <TableHead className="min-w-[8rem]">Descrição</TableHead>
                <TableHead className="min-w-[10rem] text-right whitespace-nowrap">
                  Valor
                </TableHead>
                <TableHead className="w-12" />
              </TableRow>
            </TableHeader>
            <TableBody>
              {categoryItems.length === 0 ? (
                <TableRow>
                  <TableCell colSpan={3} className="text-center text-muted-foreground">
                    Nenhum item nesta categoria
                  </TableCell>
                </TableRow>
              ) : (
                categoryItems.map((item) => (
                  <TableRow key={item._id}>
                    <TableCell className="max-w-[200px] truncate">
                      {item.description}
                    </TableCell>
                    <TableCell className="text-right font-medium whitespace-nowrap tabular-nums">
                      {displayCurrency(item.amount, hideValues)}
                    </TableCell>
                    <TableCell>
                      <Button
                        type="button"
                        variant="ghost"
                        size="icon"
                        className="h-8 w-8 text-destructive"
                        onClick={() => void handleRemove(item._id)}
                      >
                        <Trash2 className="h-4 w-4" />
                      </Button>
                    </TableCell>
                  </TableRow>
                ))
              )}
              <TableRow className="bg-muted/20 hover:bg-muted/20">
                <TableCell className="py-2">
                  <Input
                    className="h-8"
                    placeholder="Descrição"
                    value={description}
                    onChange={(e) => setDescription(e.target.value)}
                    onKeyDown={handleAddKeyDown}
                  />
                </TableCell>
                <TableCell className="py-2 min-w-[10rem]">
                  <div className="relative min-w-[9.5rem]">
                    <span className="pointer-events-none absolute left-2 top-1/2 -translate-y-1/2 text-sm text-muted-foreground">
                      R$
                    </span>
                    <Input
                      className="h-8 w-full min-w-[9.5rem] pl-9 text-right tabular-nums"
                      inputMode="numeric"
                      placeholder="0,00"
                      value={amount}
                      onChange={(e) => setAmount(formatBrlCurrencyInput(e.target.value))}
                      onKeyDown={handleAddKeyDown}
                    />
                  </div>
                </TableCell>
                <TableCell className="py-2">
                  <Button
                    type="button"
                    variant="ghost"
                    size="icon"
                    className="h-8 w-8 text-primary"
                    disabled={!canAdd}
                    onClick={() => void handleAdd()}
                  >
                    <Check className="h-4 w-4" />
                  </Button>
                </TableCell>
              </TableRow>
            </TableBody>
          </Table>
        </div>

        <DialogFooter className="flex-row items-center justify-between sm:justify-between">
          <span className="text-sm text-muted-foreground">
            {categoryItems.length}{" "}
            {categoryItems.length === 1 ? "item" : "itens"}
          </span>
          <span className="font-semibold">
            Subtotal: {displayCurrency(subtotal, hideValues)}
          </span>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

export function VehicleCostTable({ vehicleId, items }: VehicleCostTableProps) {
  const { hideValues } = useHideValues();
  const [activeCategory, setActiveCategory] = useState<VehicleCostCategory | null>(
    null,
  );

  const totalsByCategory = useMemo(() => {
    const totals: Record<VehicleCostCategory, { count: number; sum: number }> = {
      pecas: { count: 0, sum: 0 },
      custos: { count: 0, sum: 0 },
      outros: { count: 0, sum: 0 },
    };
    for (const item of items) {
      totals[item.category].count += 1;
      totals[item.category].sum += item.amount;
    }
    return totals;
  }, [items]);

  const total = items.reduce((sum, item) => sum + item.amount, 0);

  return (
    <div className="min-w-0 max-w-full space-y-4">
      <div className="grid grid-cols-3 gap-2">
        {CATEGORY_ORDER.map((category) => {
          const { count, sum } = totalsByCategory[category];
          return (
            <Button
              key={category}
              type="button"
              variant="outline"
              className="h-auto flex-col items-start gap-1 px-3 py-3 text-left"
              onClick={() => setActiveCategory(category)}
            >
              <span className="text-sm font-medium">
                {VEHICLE_COST_CATEGORY_LABELS[category]}
              </span>
              <span className="text-xs text-muted-foreground">
                {count} {count === 1 ? "item" : "itens"}
              </span>
              <span className="text-sm font-semibold tabular-nums">
                {displayCurrency(sum, hideValues)}
              </span>
            </Button>
          );
        })}
      </div>

      <div className="flex min-w-0 items-center justify-between gap-2 border-t border-card-border pt-4">
        <span className="text-lg font-semibold">Custo total</span>
        <span className="shrink-0 text-lg font-semibold">
          {displayCurrency(total, hideValues)}
        </span>
      </div>

      {activeCategory && (
        <VehicleCostCategoryDialog
          vehicleId={vehicleId}
          category={activeCategory}
          items={items}
          open={!!activeCategory}
          onOpenChange={(open) => !open && setActiveCategory(null)}
        />
      )}
    </div>
  );
}
