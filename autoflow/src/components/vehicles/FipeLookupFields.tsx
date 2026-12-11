import { useEffect, useState, type TouchEvent, type WheelEvent } from "react";
import { useAction } from "convex/react";
import { api } from "@convex/_generated/api";
import { useToast } from "@/hooks/use-toast";
import { Button } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import {
  Command,
  CommandEmpty,
  CommandGroup,
  CommandInput,
  CommandItem,
  CommandList,
} from "@/components/ui/command";
import {
  Popover,
  PopoverContent,
  PopoverTrigger,
} from "@/components/ui/popover";
import { Check, CheckCircle2, ChevronsUpDown, Loader2 } from "lucide-react";
import { cn } from "@/lib/utils";
import {
  findSelectedBrand,
  getBrandDisplayName,
  mapFipeApiVehicleType,
  parseFipePrice,
  type FipeBrand,
  type FipeLookupResult,
} from "@/lib/fipeLookup";

const fieldLabel = "text-xs font-medium text-muted-foreground";
const comboboxTriggerClass =
  "w-full justify-between gap-2 overflow-hidden bg-card border-white/10 h-10 font-normal";

type FipeSelection = {
  brandCode: string;
  modelCode: string;
  yearCode: string;
  vehicleType: "moto" | "carro" | null;
};
const fipePopoverContentClass =
  "z-[100] w-[var(--radix-popover-trigger-width)] p-0 overscroll-contain";
const fipeCommandListClass =
  "max-h-[min(300px,50vh)] overscroll-contain touch-pan-y [-webkit-overflow-scrolling:touch]";

function stopPopoverScrollBubble(e: WheelEvent | TouchEvent) {
  e.stopPropagation();
}

export type { FipeLookupResult };

type FipeLookupFieldsProps = {
  /** Quando definido, carrega apenas marcas deste tipo (onboarding). */
  fixedVehicleType?: "moto" | "carro";
  brandCode?: string;
  modelCode?: string;
  yearCode?: string;
  selectedVehicleType?: "moto" | "carro" | null;
  onSelectionChange?: (sel: {
    brandCode: string;
    modelCode: string;
    yearCode: string;
    vehicleType: "moto" | "carro" | null;
  }) => void;
  onSuccess: (result: FipeLookupResult) => void | Promise<void>;
  disabled?: boolean;
  successDisplay?: { fipeValue: number; name: string } | null;
  className?: string;
};

export function FipeLookupFields({
  fixedVehicleType,
  brandCode = "",
  modelCode = "",
  yearCode = "",
  selectedVehicleType = null,
  onSelectionChange,
  onSuccess,
  disabled,
  successDisplay,
  className,
}: FipeLookupFieldsProps) {
  const { toast } = useToast();
  const fetchBrands = useAction(api.fipe.fetchBrands);
  const fetchModels = useAction(api.fipe.fetchModels);
  const fetchYears = useAction(api.fipe.fetchYears);
  const fetchDetail = useAction(api.fipe.fetchDetail);

  const [brands, setBrands] = useState<FipeBrand[]>([]);
  const [models, setModels] = useState<{ code: string; name: string }[]>([]);
  const [years, setYears] = useState<{ code: string; name: string }[]>([]);
  const [loadingBrands, setLoadingBrands] = useState(false);
  const [loadingModels, setLoadingModels] = useState(false);
  const [loadingYears, setLoadingYears] = useState(false);
  const [loadingFipe, setLoadingFipe] = useState(false);
  const [brandPopoverOpen, setBrandPopoverOpen] = useState(false);
  const [modelPopoverOpen, setModelPopoverOpen] = useState(false);
  const [yearPopoverOpen, setYearPopoverOpen] = useState(false);
  const [brandSearch, setBrandSearch] = useState("");
  const [modelSearch, setModelSearch] = useState("");
  const [yearSearch, setYearSearch] = useState("");
  const [selection, setSelection] = useState({
    brandCode,
    modelCode,
    yearCode,
    vehicleType: selectedVehicleType,
  });

  useEffect(() => {
    setSelection({
      brandCode,
      modelCode,
      yearCode,
      vehicleType: selectedVehicleType,
    });
  }, [brandCode, modelCode, yearCode, selectedVehicleType]);

  const effectiveBrandCode = selection.brandCode;
  const effectiveModelCode = selection.modelCode;
  const effectiveYearCode = selection.yearCode;
  const fipeVehicleType = selection.vehicleType ?? fixedVehicleType ?? null;
  const selectedBrand = findSelectedBrand(brands, effectiveBrandCode, fipeVehicleType);

  useEffect(() => {
    const loadBrands = async () => {
      setLoadingBrands(true);
      try {
        if (fixedVehicleType) {
          const list = await fetchBrands({ vehicleType: fixedVehicleType });
          setBrands(
            list
              .map((b) => ({ ...b, vehicleType: fixedVehicleType }))
              .sort((a, b) => a.name.localeCompare(b.name, "pt-BR")),
          );
        } else {
          const [motoBrands, carBrands] = await Promise.all([
            fetchBrands({ vehicleType: "moto" }),
            fetchBrands({ vehicleType: "carro" }),
          ]);
          const merged: FipeBrand[] = [
            ...motoBrands.map((b) => ({ ...b, vehicleType: "moto" as const })),
            ...carBrands.map((b) => ({ ...b, vehicleType: "carro" as const })),
          ].sort((a, b) => a.name.localeCompare(b.name, "pt-BR"));
          setBrands(merged);
        }
      } catch (err) {
        console.error("Erro ao carregar marcas:", err);
      } finally {
        setLoadingBrands(false);
      }
    };

    void loadBrands();
  }, [fixedVehicleType, fetchBrands]);

  useEffect(() => {
    if (!effectiveBrandCode || !fipeVehicleType) {
      setModels([]);
      return;
    }

    const loadModels = async () => {
      setLoadingModels(true);
      try {
        const list = await fetchModels({
          vehicleType: fipeVehicleType,
          brandCode: effectiveBrandCode,
        });
        setModels(list);
      } catch (err) {
        console.error("Erro ao carregar modelos:", err);
      } finally {
        setLoadingModels(false);
      }
    };

    void loadModels();
  }, [fipeVehicleType, effectiveBrandCode, fetchModels]);

  useEffect(() => {
    if (!effectiveBrandCode || !effectiveModelCode || !fipeVehicleType) {
      setYears([]);
      return;
    }

    const loadYears = async () => {
      setLoadingYears(true);
      try {
        const list = await fetchYears({
          vehicleType: fipeVehicleType,
          brandCode: effectiveBrandCode,
          modelCode: effectiveModelCode,
        });
        setYears(list);
      } catch (err) {
        console.error("Erro ao carregar anos:", err);
      } finally {
        setLoadingYears(false);
      }
    };

    void loadYears();
  }, [fipeVehicleType, effectiveBrandCode, effectiveModelCode, fetchYears]);

  const emitSelection = (sel: FipeSelection) => {
    setSelection(sel);
    onSelectionChange?.(sel);
  };

  const fetchFipeWithSelection = async (sel: FipeSelection) => {
    const vehicleType = sel.vehicleType ?? fixedVehicleType ?? null;
    if (!vehicleType || !sel.brandCode || !sel.modelCode || !sel.yearCode) {
      return;
    }

    if (loadingFipe) {
      return;
    }

    setLoadingFipe(true);
    try {
      const detail = await fetchDetail({
        vehicleType,
        brandCode: sel.brandCode,
        modelCode: sel.modelCode,
        yearCode: sel.yearCode,
      });

      const fipeValue = parseFipePrice(detail.price);
      const brand = findSelectedBrand(brands, sel.brandCode, vehicleType);
      const brandName = brand?.name ?? detail.brand;
      const modelName =
        models.find((m) => m.code === sel.modelCode)?.name ?? detail.model;
      const yearLabel =
        years.find((y) => y.code === sel.yearCode)?.name ?? String(detail.modelYear);
      const confirmedType = mapFipeApiVehicleType(detail.vehicleType) ?? vehicleType;

      const lookupResult: FipeLookupResult = {
        name: `${brandName} ${modelName}`.trim(),
        fipeValue,
        fipeBrandCode: sel.brandCode,
        fipeModelCode: sel.modelCode,
        fipeYearCode: sel.yearCode,
        brandName,
        modelName,
        yearLabel,
        vehicleType: confirmedType,
      };

      await onSuccess(lookupResult);

      toast({ title: "Valor FIPE carregado com sucesso" });
    } catch (err) {
      if (err instanceof Error && err.message.includes("Consulta FIPE já em andamento")) {
        return;
      }
      toast({
        title: "Erro na consulta FIPE",
        description: err instanceof Error ? err.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setLoadingFipe(false);
    }
  };

  return (
    <div className={cn("space-y-4", className)}>
      <div className="space-y-4">
        <div className="space-y-2">
          <Label className={fieldLabel}>Marca</Label>
          <Popover
            modal
            open={brandPopoverOpen}
            onOpenChange={(open) => {
              setBrandPopoverOpen(open);
              if (!open) setBrandSearch("");
            }}
          >
            <PopoverTrigger asChild>
              <Button
                variant="outline"
                role="combobox"
                className={comboboxTriggerClass}
                disabled={loadingBrands || disabled}
              >
                <span className="flex-1 truncate text-left">
                  {selectedBrand
                    ? getBrandDisplayName(selectedBrand, brands)
                    : effectiveBrandCode && (loadingBrands || brands.length === 0)
                      ? "Carregando..."
                      : loadingBrands
                        ? "Carregando..."
                        : "Marca..."}
                </span>
                <ChevronsUpDown className="h-4 w-4 shrink-0 opacity-50" />
              </Button>
            </PopoverTrigger>
            <PopoverContent
              align="start"
              className={fipePopoverContentClass}
              onWheel={stopPopoverScrollBubble}
              onTouchMove={stopPopoverScrollBubble}
            >
              <Command
                shouldFilter={brandSearch.trim().length > 0}
                className="max-h-[min(340px,55vh)]"
              >
                <CommandInput
                  placeholder="Busque uma marca..."
                  value={brandSearch}
                  onValueChange={setBrandSearch}
                />
                <CommandList className={fipeCommandListClass}>
                  {brandSearch.trim().length === 0 ? (
                    <p className="py-6 text-center text-sm text-muted-foreground">
                      Digite para buscar marcas
                    </p>
                  ) : (
                    <>
                      <CommandEmpty>Nenhuma marca encontrada</CommandEmpty>
                      <CommandGroup>
                        {brands.map((brand) => {
                          const displayName = getBrandDisplayName(brand, brands);
                          const isSelected =
                            effectiveBrandCode === brand.code &&
                            fipeVehicleType === brand.vehicleType;
                          return (
                            <CommandItem
                              key={`${brand.vehicleType}-${brand.code}`}
                              value={displayName}
                              onSelect={() => {
                                if (isSelected) {
                                  emitSelection({
                                    brandCode: "",
                                    modelCode: "",
                                    yearCode: "",
                                    vehicleType: null,
                                  });
                                } else {
                                  emitSelection({
                                    brandCode: brand.code,
                                    modelCode: "",
                                    yearCode: "",
                                    vehicleType: brand.vehicleType,
                                  });
                                }
                                setBrandPopoverOpen(false);
                              }}
                            >
                              <Check
                                className={cn(
                                  "mr-2 h-4 w-4",
                                  isSelected ? "opacity-100" : "opacity-0",
                                )}
                              />
                              {displayName}
                            </CommandItem>
                          );
                        })}
                      </CommandGroup>
                    </>
                  )}
                </CommandList>
              </Command>
            </PopoverContent>
          </Popover>
        </div>

        <div className="space-y-2">
          <Label className={fieldLabel}>Modelo</Label>
          <Popover
            modal
            open={modelPopoverOpen}
            onOpenChange={(open) => {
              setModelPopoverOpen(open);
              if (!open) setModelSearch("");
            }}
          >
            <PopoverTrigger asChild>
              <Button
                variant="outline"
                role="combobox"
                className={comboboxTriggerClass}
                disabled={loadingModels || !effectiveBrandCode || disabled}
              >
                <span className="flex-1 truncate text-left">
                  {effectiveModelCode
                    ? (models.find((m) => m.code === effectiveModelCode)?.name ??
                        (loadingModels || models.length === 0
                          ? "Carregando..."
                          : "Modelo..."))
                    : loadingModels
                      ? "Carregando..."
                      : "Modelo..."}
                </span>
                <ChevronsUpDown className="h-4 w-4 shrink-0 opacity-50" />
              </Button>
            </PopoverTrigger>
            <PopoverContent
              align="start"
              className={fipePopoverContentClass}
              onWheel={stopPopoverScrollBubble}
              onTouchMove={stopPopoverScrollBubble}
            >
              <Command
                shouldFilter={modelSearch.trim().length > 0}
                className="max-h-[min(340px,55vh)]"
              >
                <CommandInput
                  placeholder="Busque um modelo..."
                  value={modelSearch}
                  onValueChange={setModelSearch}
                />
                <CommandList className={fipeCommandListClass}>
                  {modelSearch.trim().length === 0 ? (
                    <p className="py-6 text-center text-sm text-muted-foreground">
                      Digite para buscar modelos
                    </p>
                  ) : (
                    <>
                      <CommandEmpty>Nenhum modelo encontrado</CommandEmpty>
                      <CommandGroup>
                        {models.map((model) => (
                          <CommandItem
                            key={model.code}
                            value={model.name}
                            onSelect={(currentName) => {
                              const selectedModel = models.find(
                                (m) => m.name.toLowerCase() === currentName.toLowerCase(),
                              );
                              if (selectedModel) {
                                emitSelection({
                                  brandCode: effectiveBrandCode,
                                  modelCode:
                                    selectedModel.code === effectiveModelCode
                                      ? ""
                                      : selectedModel.code,
                                  yearCode: "",
                                  vehicleType: fipeVehicleType,
                                });
                              }
                              setModelPopoverOpen(false);
                            }}
                          >
                            <Check
                              className={cn(
                                "mr-2 h-4 w-4",
                                effectiveModelCode === model.code ? "opacity-100" : "opacity-0",
                              )}
                            />
                            {model.name}
                          </CommandItem>
                        ))}
                      </CommandGroup>
                    </>
                  )}
                </CommandList>
              </Command>
            </PopoverContent>
          </Popover>
        </div>

        <div className="space-y-2">
          <Label className={fieldLabel}>Ano</Label>
          <Popover
            modal
            open={yearPopoverOpen}
            onOpenChange={(open) => {
              setYearPopoverOpen(open);
              if (!open) setYearSearch("");
            }}
          >
            <PopoverTrigger asChild>
              <Button
                variant="outline"
                role="combobox"
                className={comboboxTriggerClass}
                disabled={loadingYears || !effectiveModelCode || disabled}
              >
                <span className="flex-1 truncate text-left">
                  {effectiveYearCode
                    ? (years.find((y) => y.code === effectiveYearCode)?.name ??
                        (loadingYears || years.length === 0
                          ? "Carregando..."
                          : "Ano..."))
                    : loadingYears
                      ? "Carregando..."
                      : "Ano..."}
                </span>
                <ChevronsUpDown className="h-4 w-4 shrink-0 opacity-50" />
              </Button>
            </PopoverTrigger>
            <PopoverContent
              align="start"
              className={fipePopoverContentClass}
              onWheel={stopPopoverScrollBubble}
              onTouchMove={stopPopoverScrollBubble}
            >
              <Command
                shouldFilter={yearSearch.trim().length > 0}
                className="max-h-[min(340px,55vh)]"
              >
                <CommandInput
                  placeholder="Busque um ano..."
                  value={yearSearch}
                  onValueChange={setYearSearch}
                />
                <CommandList className={fipeCommandListClass}>
                  {yearSearch.trim().length === 0 ? (
                    <p className="py-6 text-center text-sm text-muted-foreground">
                      Digite para buscar anos
                    </p>
                  ) : (
                    <>
                      <CommandEmpty>Nenhum ano encontrado</CommandEmpty>
                      <CommandGroup>
                        {years.map((year) => (
                          <CommandItem
                            key={year.code}
                            value={year.name}
                            onSelect={(currentName) => {
                              const selectedYear = years.find(
                                (y) => y.name.toLowerCase() === currentName.toLowerCase(),
                              );
                              if (selectedYear) {
                                const newYearCode =
                                  selectedYear.code === effectiveYearCode
                                    ? ""
                                    : selectedYear.code;
                                const newSel: FipeSelection = {
                                  brandCode: effectiveBrandCode,
                                  modelCode: effectiveModelCode,
                                  yearCode: newYearCode,
                                  vehicleType: fipeVehicleType,
                                };
                                emitSelection(newSel);
                                setYearPopoverOpen(false);
                                if (newYearCode) {
                                  void fetchFipeWithSelection(newSel);
                                }
                              }
                            }}
                          >
                            <Check
                              className={cn(
                                "mr-2 h-4 w-4",
                                effectiveYearCode === year.code ? "opacity-100" : "opacity-0",
                              )}
                            />
                            {year.name}
                          </CommandItem>
                        ))}
                      </CommandGroup>
                    </>
                  )}
                </CommandList>
              </Command>
            </PopoverContent>
          </Popover>
        </div>
      </div>

      {loadingFipe ? (
        <div className="flex items-center gap-2 text-sm text-muted-foreground">
          <Loader2 className="h-4 w-4 animate-spin" />
          Consultando valor FIPE...
        </div>
      ) : null}

      {successDisplay ? (
        <div className="flex items-start gap-3 rounded-lg border border-primary/30 bg-primary/10 p-4">
          <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-primary" />
          <div className="min-w-0">
            <p className="text-sm font-medium text-foreground">Valor FIPE encontrado</p>
            <p className="text-lg font-semibold text-primary tabular-nums">
              {successDisplay.fipeValue.toLocaleString("pt-BR", {
                style: "currency",
                currency: "BRL",
              })}
            </p>
            {successDisplay.name.trim() ? (
              <p className="mt-1 break-words text-xs text-muted-foreground">
                {successDisplay.name}
              </p>
            ) : null}
          </div>
        </div>
      ) : null}
    </div>
  );
}
