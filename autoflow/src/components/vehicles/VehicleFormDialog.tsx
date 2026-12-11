import {
  useEffect,
  useRef,
  useState,
  type ReactNode,
} from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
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
import { Textarea } from "@/components/ui/textarea";
import {
  ArrowRight,
  Bike,
  Car,
  Check,
  Loader2,
  Plus,
  Search,
} from "lucide-react";
import { cn } from "@/lib/utils";
import { ImageUpload } from "@/components/admin/ImageUpload";
import { FipeLookupFields } from "@/components/vehicles/FipeLookupFields";
import { AnimatePresence, motion } from "framer-motion";

type VehicleForm = {
  name: string;
  vehicleType: "moto" | "carro";
  plateOrChassis: string;
  sourceType: "fornecedor" | "leilao";
  sourceName: string;
  purchaseDate: string;
  saleDate: string;
  fipeValue: string;
  salePrice: string;
  status: "em_estoque" | "vendido";
  notes: string;
  photoStorageId?: Id<"_storage">;
  fipeBrand: string;
  fipeModel: string;
  fipeYear: string;
};

const defaultForm: VehicleForm = {
  name: "",
  vehicleType: "moto",
  plateOrChassis: "",
  sourceType: "leilao",
  sourceName: "",
  purchaseDate: "",
  saleDate: "",
  fipeValue: "",
  salePrice: "",
  status: "em_estoque",
  notes: "",
  photoStorageId: undefined,
  fipeBrand: "",
  fipeModel: "",
  fipeYear: "",
};

const FORM_STEPS = [
  {
    id: "identificacao",
    title: "Identificação",
    description: "Consulte a FIPE do veículo",
  },
  {
    id: "detalhes",
    title: "Detalhes",
    description: "Nome, status, foto e identificação física",
  },
  {
    id: "origem",
    title: "Origem e valores",
    description: "De onde veio e quanto vale",
  },
] as const;

const fieldLabel = "text-xs font-medium text-muted-foreground";
const fieldInput = "bg-background border-white/10 min-h-11";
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
    <div className={cn("space-y-4", className)}>
      <p className="text-[10px] font-semibold uppercase tracking-widest text-muted-foreground">
        {title}
      </p>
      {children}
    </div>
  );
}

function dateInputToMs(value: string): number | undefined {
  if (!value) return undefined;
  const ms = new Date(`${value}T12:00:00`).getTime();
  return Number.isNaN(ms) ? undefined : ms;
}

function msToDateInput(ms?: number): string {
  if (!ms) return "";
  return new Date(ms).toISOString().slice(0, 10);
}

type VehicleFormDialogProps = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  vehicleId?: Id<"vehicles">;
  initial?: {
    name: string;
    vehicleType: "moto" | "carro";
    plateOrChassis: string;
    sourceType: "fornecedor" | "leilao";
    sourceName: string;
    purchaseDate?: number;
    saleDate?: number;
    fipeValue?: number;
    fipeBrandCode?: string;
    fipeModelCode?: string;
    fipeYearCode?: string;
    salePrice?: number;
    status: "em_estoque" | "vendido";
    notes?: string;
    photoStorageId?: string;
  };
  defaultVehicleType?: "moto" | "carro";
  onSuccess?: (id: Id<"vehicles">) => void;
};

export function VehicleFormDialog({
  open,
  onOpenChange,
  vehicleId,
  initial,
  defaultVehicleType,
  onSuccess,
}: VehicleFormDialogProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const createVehicle = useMutation(api.vehicles.create);
  const updateVehicle = useMutation(api.vehicles.update);

  const [form, setForm] = useState<VehicleForm>(defaultForm);
  const [currentStep, setCurrentStep] = useState(0);
  const [saving, setSaving] = useState(false);
  const [fipeVehicleType, setFipeVehicleType] = useState<"moto" | "carro" | null>(null);
  const [photoFromCatalog, setPhotoFromCatalog] = useState(false);
  const userClearedPhotoRef = useRef(false);
  const dialogInitializedRef = useRef(false);

  const catalogPhoto = useQuery(
    api.vehicleModelPhotos.getByFipeModel,
    token && form.fipeBrand && form.fipeModel
      ? {
          token,
          vehicleType: form.vehicleType,
          fipeBrandCode: form.fipeBrand,
          fipeModelCode: form.fipeModel,
        }
      : "skip",
  );

  const isLastStep = currentStep === FORM_STEPS.length - 1;

  useEffect(() => {
    if (photoFromCatalog) {
      setForm((prev) => ({ ...prev, photoStorageId: undefined }));
      setPhotoFromCatalog(false);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps -- limpa foto do catálogo ao trocar modelo FIPE
  }, [form.fipeBrand, form.fipeModel, form.vehicleType]);

  useEffect(() => {
    if (!open || userClearedPhotoRef.current) return;
    if (form.photoStorageId) return;
    if (vehicleId && initial?.photoStorageId) return;
    if (!catalogPhoto?.photoStorageId) return;

    setForm((prev) => ({
      ...prev,
      photoStorageId: catalogPhoto.photoStorageId,
    }));
    setPhotoFromCatalog(true);
  }, [
    open,
    catalogPhoto,
    form.photoStorageId,
    vehicleId,
    initial?.photoStorageId,
  ]);

  useEffect(() => {
    if (!open) {
      dialogInitializedRef.current = false;
      return;
    }
    if (dialogInitializedRef.current) return;
    dialogInitializedRef.current = true;

    setCurrentStep(vehicleId ? 1 : 0);
    userClearedPhotoRef.current = false;
    setPhotoFromCatalog(false);
    if (initial) {
      setFipeVehicleType(initial.vehicleType);
      setForm({
        name: initial.name,
        vehicleType: initial.vehicleType,
        plateOrChassis: initial.plateOrChassis,
        sourceType: initial.sourceType,
        sourceName: initial.sourceName,
        purchaseDate: msToDateInput(initial.purchaseDate),
        saleDate: msToDateInput(initial.saleDate),
        fipeValue: initial.fipeValue?.toString() ?? "",
        salePrice: initial.salePrice?.toString() ?? "",
        status: initial.status,
        notes: initial.notes ?? "",
        photoStorageId: initial.photoStorageId as Id<"_storage"> | undefined,
        fipeBrand: initial.fipeBrandCode ?? "",
        fipeModel: initial.fipeModelCode ?? "",
        fipeYear: initial.fipeYearCode ?? "",
      });
    } else {
      setFipeVehicleType(null);
      setForm({
        ...defaultForm,
        vehicleType: defaultVehicleType ?? "moto",
        sourceType: defaultVehicleType === "carro" ? "leilao" : "fornecedor",
      });
    }
  }, [open, initial, defaultVehicleType, vehicleId]);

  const validateStep = (step: number): boolean => {
    if (step === 0 && !form.fipeValue && !vehicleId) {
      toast({
        title: "Selecione marca, modelo e ano para consultar a FIPE",
        variant: "destructive",
      });
      return false;
    }
    if (step === 1 && !form.name.trim()) {
      toast({
        title: "Informe o nome do veículo",
        variant: "destructive",
      });
      return false;
    }
    if (step === 1 && !form.plateOrChassis.trim()) {
      toast({
        title: "Informe a placa ou chassi",
        variant: "destructive",
      });
      return false;
    }
    if (step === 2 && !form.sourceName.trim()) {
      toast({
        title: `Informe o ${form.sourceType === "leilao" ? "leilão" : "fornecedor"}`,
        variant: "destructive",
      });
      return false;
    }
    return true;
  };

  const handleNext = () => {
    if (!validateStep(currentStep)) return;
    setCurrentStep((s) => Math.min(s + 1, FORM_STEPS.length - 1));
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!token) return;

    // Enter em campos das etapas anteriores não deve validar/salvar a etapa final
    if (currentStep < FORM_STEPS.length - 1 && !vehicleId) {
      handleNext();
      return;
    }

    const stepsToValidate = vehicleId ? [1, 2] : [0, 1, 2];
    if (!stepsToValidate.every((step) => validateStep(step))) return;

    setSaving(true);
    try {
      const payload = {
        token,
        name: form.name.trim(),
        vehicleType: form.vehicleType,
        plateOrChassis: form.plateOrChassis.trim(),
        sourceType: form.sourceType,
        sourceName: form.sourceName.trim(),
        purchaseDate: dateInputToMs(form.purchaseDate),
        saleDate: form.status === "vendido" ? dateInputToMs(form.saleDate) : undefined,
        fipeValue: form.fipeValue ? Number(form.fipeValue) : undefined,
        salePrice:
          form.status === "vendido"
            ? form.salePrice
              ? Number(form.salePrice)
              : undefined
            : undefined,
        status: form.status,
        notes: form.notes.trim() || undefined,
        photoStorageId: form.photoStorageId,
        fipeBrandCode: form.fipeBrand || undefined,
        fipeModelCode: form.fipeModel || undefined,
        fipeYearCode: form.fipeYear || undefined,
      };

      if (vehicleId) {
        await updateVehicle({ ...payload, vehicleId });
        toast({ title: "Veículo atualizado" });
        onOpenChange(false);
      } else {
        const id = await createVehicle(payload);
        toast({ title: "Veículo cadastrado" });
        onOpenChange(false);
        onSuccess?.(id);
      }
    } catch (err) {
      toast({
        title: "Erro ao salvar",
        description: err instanceof Error ? err.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setSaving(false);
    }
  };

  const VehicleIcon = form.vehicleType === "moto" ? Bike : Car;

  const renderIdentificationStep = () => (
    <div className="rounded-xl p-4 sm:p-5 space-y-5">
      <div className="flex items-center gap-2">
        <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-primary/10 text-primary">
          <Search className="h-4 w-4" />
        </div>
        <p className="text-sm font-semibold text-foreground">Consultar Tabela FIPE</p>
      </div>

      <FipeLookupFields
        brandCode={form.fipeBrand}
        modelCode={form.fipeModel}
        yearCode={form.fipeYear}
        selectedVehicleType={fipeVehicleType}
        onSelectionChange={(sel) => {
          setFipeVehicleType(sel.vehicleType);
          setForm((prev) => ({
            ...prev,
            fipeBrand: sel.brandCode,
            fipeModel: sel.modelCode,
            fipeYear: sel.yearCode,
            vehicleType: sel.vehicleType ?? prev.vehicleType,
          }));
        }}
        onSuccess={(result) => {
          setFipeVehicleType(result.vehicleType);
          setForm((prev) => ({
            ...prev,
            vehicleType: result.vehicleType,
            fipeValue: result.fipeValue.toString(),
            name: result.name,
            fipeBrand: result.fipeBrandCode,
            fipeModel: result.fipeModelCode,
            fipeYear: result.fipeYearCode,
          }));
        }}
        successDisplay={
          form.fipeValue
            ? { fipeValue: Number(form.fipeValue), name: form.name }
            : null
        }
      />
    </div>
  );

  const renderDetailsStep = () => (
    <div className="space-y-6">
      <FormSection title="Identificação">
        <div className="space-y-4">
          <div className="space-y-2">
            <Label htmlFor="name" className={fieldLabel}>
              Nome do veículo
            </Label>
            <Input
              id="name"
              value={form.name}
              onChange={(e) => setForm({ ...form, name: e.target.value })}
              placeholder="Ex: Honda CG 160"
              className={cn(fieldInput, "bg-card")}
            />
          </div>
          <div className="space-y-2">
            <Label className={fieldLabel}>Status</Label>
            <div className="flex gap-1 rounded-lg border border-white/10 bg-card p-1">
              <button
                type="button"
                className={cn(
                  "flex-1 rounded-md py-2 text-sm font-medium transition-colors",
                  form.status === "em_estoque"
                    ? "bg-primary text-primary-foreground shadow-sm"
                    : "text-muted-foreground hover:text-foreground",
                )}
                onClick={() => setForm({ ...form, status: "em_estoque" })}
              >
                Em estoque
              </button>
              <button
                type="button"
                className={cn(
                  "flex-1 rounded-md py-2 text-sm font-medium transition-colors",
                  form.status === "vendido"
                    ? "bg-primary text-primary-foreground shadow-sm"
                    : "text-muted-foreground hover:text-foreground",
                )}
                onClick={() => setForm({ ...form, status: "vendido" })}
              >
                Vendido
              </button>
            </div>
          </div>
          {form.status === "vendido" && (
            <div className="space-y-2">
              <Label htmlFor="saleDate" className={fieldLabel}>
                Data da venda
              </Label>
              <Input
                id="saleDate"
                type="date"
                value={form.saleDate}
                onChange={(e) => setForm({ ...form, saleDate: e.target.value })}
                className={cn(fieldInput, "bg-card")}
              />
            </div>
          )}
        </div>
      </FormSection>

      <FormSection title="Veículo">
        <div className="space-y-4">
          <div className="rounded-xl border border-dashed border-white/10 bg-card/50 p-3">
            <Label className={cn(fieldLabel, "mb-2 block")}>Foto do veículo</Label>
            <ImageUpload
              value={(form.photoStorageId as string) || ""}
              onChange={(storageId) => {
                const nextId = (storageId as Id<"_storage">) || undefined;
                if (!nextId) {
                  userClearedPhotoRef.current = true;
                  setPhotoFromCatalog(false);
                } else if (nextId !== catalogPhoto?.photoStorageId) {
                  setPhotoFromCatalog(false);
                }
                setForm({
                  ...form,
                  photoStorageId: nextId,
                });
              }}
              className="aspect-video"
            />
            {photoFromCatalog && (
              <p className="mt-2 text-xs text-muted-foreground">
                Foto sugerida da comunidade
              </p>
            )}
          </div>
          <div className="space-y-2">
            <Label htmlFor="plate" className={fieldLabel}>
              Placa / Chassi
            </Label>
            <Input
              id="plate"
              value={form.plateOrChassis}
              onChange={(e) => setForm({ ...form, plateOrChassis: e.target.value })}
              placeholder="Ex: ABC1D23 ou número do chassi"
              className={cn(fieldInput, "bg-card")}
            />
          </div>
        </div>
      </FormSection>
    </div>
  );

  const renderOriginStep = () => (
    <div className="space-y-6">
      <FormSection title="Origem">
        <div className="rounded-xl border border-white/5 bg-card p-4 space-y-4">
          <div className="space-y-2">
            <Label className={fieldLabel}>Tipo de origem</Label>
            <div className="flex gap-1 rounded-lg border border-white/10 bg-background p-1">
              <button
                type="button"
                className={cn(
                  "flex-1 rounded-md py-2 text-sm font-medium transition-colors",
                  form.sourceType === "fornecedor"
                    ? "bg-primary text-primary-foreground shadow-sm"
                    : "text-muted-foreground hover:text-foreground",
                )}
                onClick={() => setForm({ ...form, sourceType: "fornecedor" })}
              >
                Fornecedor
              </button>
              <button
                type="button"
                className={cn(
                  "flex-1 rounded-md py-2 text-sm font-medium transition-colors",
                  form.sourceType === "leilao"
                    ? "bg-primary text-primary-foreground shadow-sm"
                    : "text-muted-foreground hover:text-foreground",
                )}
                onClick={() => setForm({ ...form, sourceType: "leilao" })}
              >
                Leilão
              </button>
            </div>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div className="space-y-2 sm:col-span-2">
              <Label htmlFor="sourceName" className={fieldLabel}>
                {form.sourceType === "leilao" ? "Leilão" : "Fornecedor"}
              </Label>
              <Input
                id="sourceName"
                value={form.sourceName}
                onChange={(e) => setForm({ ...form, sourceName: e.target.value })}
                className={fieldInput}
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="purchaseDate" className={fieldLabel}>
                Data da compra
              </Label>
              <Input
                id="purchaseDate"
                type="date"
                value={form.purchaseDate}
                onChange={(e) => setForm({ ...form, purchaseDate: e.target.value })}
                className={fieldInput}
              />
            </div>
          </div>
        </div>
      </FormSection>

      <FormSection title="Financeiro">
        <div className="rounded-xl border border-white/5 bg-card p-4 space-y-4">
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div className="space-y-2">
              <Label htmlFor="fipe" className={fieldLabel}>
                FIPE (R$)
              </Label>
              <Input
                id="fipe"
                type="number"
                min="0"
                step="0.01"
                value={form.fipeValue}
                onChange={(e) => setForm({ ...form, fipeValue: e.target.value })}
                className={fieldInput}
              />
              <p className="text-[11px] text-muted-foreground">
                Preenchido automaticamente na etapa FIPE
              </p>
            </div>
            {form.status === "vendido" && (
              <div className="space-y-2">
                <Label htmlFor="salePrice" className={fieldLabel}>
                  Preço da venda (R$)
                </Label>
                <Input
                  id="salePrice"
                  type="number"
                  min="0"
                  step="0.01"
                  value={form.salePrice}
                  onChange={(e) => setForm({ ...form, salePrice: e.target.value })}
                  className={fieldInput}
                />
              </div>
            )}
          </div>
          <div className="space-y-2">
            <Label htmlFor="notes" className={fieldLabel}>
              Observações
            </Label>
            <Textarea
              id="notes"
              value={form.notes}
              onChange={(e) => setForm({ ...form, notes: e.target.value })}
              rows={3}
              className={cn(fieldInput, "resize-none min-h-[5.5rem]")}
            />
          </div>
        </div>
      </FormSection>
    </div>
  );

  const renderCurrentStep = () => {
    switch (currentStep) {
      case 0:
        return renderIdentificationStep();
      case 1:
        return renderDetailsStep();
      case 2:
        return renderOriginStep();
      default:
        return null;
    }
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent
        fullscreenMobile
        className={cn(
          "flex flex-col gap-0 overflow-hidden border-white/5 p-0",
          "md:max-h-[90vh] md:max-w-lg md:rounded-2xl",
        )}
      >
        <DialogHeader className="px-6 pb-2 pt-6">
          <div className="flex items-start gap-3 pr-6">
            <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-primary/10 text-primary">
              <VehicleIcon className="h-5 w-5" />
            </div>
            <div className="min-w-0 flex-1 space-y-1">
              <DialogTitle>{vehicleId ? "Editar veículo" : "Novo veículo"}</DialogTitle>
              <DialogDescription>{FORM_STEPS[currentStep]?.description}</DialogDescription>
            </div>
          </div>
        </DialogHeader>

        <form onSubmit={handleSubmit} className="flex min-h-0 flex-1 flex-col">
          <div className="min-h-0 flex-1 overflow-y-auto px-6 py-2">
            <AnimatePresence mode="wait">
              <motion.div
                key={currentStep}
                initial={{ opacity: 0, x: 12 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -12 }}
                transition={{ duration: 0.2 }}
              >
                {renderCurrentStep()}
              </motion.div>
            </AnimatePresence>
          </div>

          <DialogFooter className="sticky bottom-0 z-10 flex-row justify-between gap-2 border-t border-white/5 bg-card px-6 py-4 pb-[calc(1rem+var(--safe-bottom))] sm:justify-between md:pb-4">
            <Button
              type="button"
              variant="outline"
              className="border-white/10"
              onClick={() => onOpenChange(false)}
            >
              Cancelar
            </Button>
            <div className="flex gap-2">
              {currentStep > 0 && (
                <Button
                  type="button"
                  variant="outline"
                  className="border-white/10"
                  onClick={() => setCurrentStep((s) => s - 1)}
                >
                  Voltar
                </Button>
              )}
              {vehicleId && !isLastStep && (
                <Button type="submit" disabled={saving} variant="secondary">
                  {saving ? (
                    <>
                      <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                      Salvando...
                    </>
                  ) : (
                    <>
                      <Check className="mr-2 h-4 w-4" />
                      Salvar
                    </>
                  )}
                </Button>
              )}
              {isLastStep ? (
                <Button type="submit" disabled={saving} className="btn-primary-glow">
                  {saving ? (
                    <>
                      <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                      Salvando...
                    </>
                  ) : vehicleId ? (
                    <>
                      <Check className="mr-2 h-4 w-4" />
                      Salvar
                    </>
                  ) : (
                    <>
                      <Plus className="mr-2 h-4 w-4" />
                      Cadastrar
                    </>
                  )}
                </Button>
              ) : (
                <Button type="button" onClick={handleNext} className="btn-primary-glow">
                  Próximo
                  <ArrowRight className="ml-2 h-4 w-4" />
                </Button>
              )}
            </div>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
