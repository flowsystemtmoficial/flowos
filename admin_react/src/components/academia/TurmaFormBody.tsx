import { useEffect, useState, type ReactNode } from "react";
import { Link } from "wouter";
import { FormPageActions } from "@/components/layout/FormPageActions";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import {
  Layers,
  Plus,
  Users,
  Users2,
  Loader2,
  Clock,
  CalendarDays,
  Check,
  ChevronDown,
} from "lucide-react";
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
  Command,
  CommandEmpty,
  CommandGroup,
  CommandInput,
  CommandItem,
  CommandList,
} from "@/components/ui/command";
import { useToast } from "@/hooks/use-toast";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { Button } from "@/components/ui/button";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { cn } from "@/lib/utils";
import { ACADEMIA_ROUTES } from "@/lib/academiaRoutes";
import type { Id } from "@convex/_generated/dataModel";
import type { TurmaStat } from "@/lib/turmaTypes";
import {
  DAYS_OF_WEEK,
  TARGET_AUDIENCES,
  GENDERS,
  TIME_OPTIONS,
  uniqueModalities,
} from "@/pages/categorias/categoriasConstants";

const fieldLabelClass = "text-xs font-semibold uppercase tracking-wide text-muted-foreground";

const ICON_OPTIONS = [
  { id: "karate", label: "Artes Marciais", emoji: "🥋" },
  { id: "boxing", label: "Boxe / Thai", emoji: "🥊" },
  { id: "wrestling", label: "Wrestling", emoji: "🤼" },
  { id: "gym", label: "Funcional", emoji: "🏋️" },
  { id: "mma", label: "MMA", emoji: "👊" },
] as const;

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

function selectedChipClass(active: boolean, accent: "orange" | "blue" | "purple" = "orange") {
  const colors = {
    orange: "bg-orange-500 border-orange-500 text-white shadow-lg shadow-orange-500/10",
    blue: "bg-blue-500 border-blue-500 text-white shadow-lg shadow-blue-500/10",
    purple: "bg-purple-500 border-purple-500 text-white shadow-lg shadow-purple-500/10",
  };
  return cn(
    "transition-all border",
    active
      ? colors[accent]
      : "bg-muted/50 border-card-border text-muted-foreground hover:border-orange-500/50",
  );
}

export type TurmaFormBodyProps = {
  editingCategory?: TurmaStat | null;
  defaultModalitiesOnly?: boolean;
  cancelHref: string;
  onSaved: (categoryId: Id<"categories">) => void;
};

export function TurmaFormBody({
  editingCategory = null,
  defaultModalitiesOnly = false,
  cancelHref,
  onSaved,
}: TurmaFormBodyProps) {
  const { token } = useAuth();
  const { myCT } = useCt();
  const updateCT = useMutation(api.cts.updateCT);
  const activeInstructors = useQuery(api.members.listActiveByCT, token ? { token } : "skip");
  const createCategory = useMutation(api.categories.createCategory);
  const updateCategory = useMutation(api.categories.updateCategory);
  const updateDefaultCatchAllModalities = useMutation(
    api.categories.updateDefaultCatchAllModalities,
  );

  const { toast } = useToast();
  const [isSaving, setIsSaving] = useState(false);
  const [startTime, setStartTime] = useState("08:00");
  const [endTime, setEndTime] = useState("09:00");
  const [selectedDays, setSelectedDays] = useState<number[]>([]);
  const [selectedModalities, setSelectedModalities] = useState<string[]>([]);
  const [selectedTargets, setSelectedTargets] = useState<string[]>([]);
  const [selectedGenders, setSelectedGenders] = useState<string[]>([]);
  const [newModality, setNewModality] = useState("");
  const [iconType, setIconType] = useState("karate");
  const [openStartTime, setOpenStartTime] = useState(false);
  const [openEndTime, setOpenEndTime] = useState(false);
  const [instructorId, setInstructorId] = useState<Id<"members"> | "">("");
  const [hydratedKey, setHydratedKey] = useState<string | null>(null);

  useEffect(() => {
    const key = defaultModalitiesOnly
      ? `modalities-${editingCategory?.categoryId ?? "none"}`
      : (editingCategory?.categoryId ?? "new");

    if (hydratedKey === key) return;

    setNewModality("");
    setOpenStartTime(false);
    setOpenEndTime(false);

    if (defaultModalitiesOnly && editingCategory) {
      setSelectedModalities(uniqueModalities(editingCategory.modalities));
      setHydratedKey(key);
      return;
    }

    if (editingCategory) {
      setStartTime(editingCategory.startTime || "08:00");
      setEndTime(editingCategory.endTime || "09:00");
      setSelectedDays(editingCategory.days || []);
      setSelectedModalities(editingCategory.modalities || []);
      setSelectedTargets(editingCategory.targetAudience || []);
      setSelectedGenders(editingCategory.gender || []);
      setIconType(editingCategory.iconType || "karate");
      setInstructorId(editingCategory.instructorId ?? "");
      setHydratedKey(key);
      return;
    }

    setStartTime("08:00");
    setEndTime("09:00");
    setSelectedDays([]);
    setSelectedModalities([]);
    setSelectedTargets([]);
    setSelectedGenders([]);
    setIconType("karate");
    setInstructorId("");
    setHydratedKey(key);
  }, [editingCategory, defaultModalitiesOnly, hydratedKey]);

  const handleAddModality = async () => {
    if (!token || !myCT || !newModality.trim()) return;
    const mod = newModality.trim();
    if (myCT.modalities?.includes(mod)) {
      toast({ variant: "destructive", title: "Erro", description: "Esta modalidade já existe." });
      return;
    }

    try {
      await updateCT({
        token,
        modalities: [...(myCT.modalities || []), mod],
      });
      setSelectedModalities([...selectedModalities, mod]);
      setNewModality("");
      toast({ title: "Modalidade adicionada!" });
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao adicionar",
        description: error instanceof Error ? error.message : "Erro desconhecido",
      });
    }
  };

  const handleSaveDefaultModalities = async () => {
    if (!token || !editingCategory) return;
    if (selectedModalities.length === 0) {
      toast({
        variant: "destructive",
        title: "Erro",
        description: "Selecione pelo menos uma modalidade.",
      });
      return;
    }

    setIsSaving(true);
    try {
      await updateDefaultCatchAllModalities({
        token,
        modalities: uniqueModalities(selectedModalities),
      });
      toast({ title: "Modalidades da turma padrão atualizadas" });
      onSaved(editingCategory.categoryId);
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao salvar",
        description: error instanceof Error ? error.message : "Erro desconhecido",
      });
    } finally {
      setIsSaving(false);
    }
  };

  const handleSave = async () => {
    if (!token) return;
    if (defaultModalitiesOnly) {
      await handleSaveDefaultModalities();
      return;
    }

    if (selectedModalities.length === 0) {
      toast({
        variant: "destructive",
        title: "Erro",
        description: "Selecione pelo menos uma modalidade.",
      });
      return;
    }
    if (selectedDays.length === 0) {
      toast({
        variant: "destructive",
        title: "Erro",
        description: "Selecione pelo menos um dia da semana.",
      });
      return;
    }
    if (selectedTargets.length === 0) {
      toast({
        variant: "destructive",
        title: "Erro",
        description: "Selecione pelo menos um público-alvo.",
      });
      return;
    }
    if (selectedGenders.length === 0) {
      toast({
        variant: "destructive",
        title: "Erro",
        description: "Selecione pelo menos um sexo.",
      });
      return;
    }

    const startNum = parseInt(startTime.replace(":", ""), 10);
    const endNum = parseInt(endTime.replace(":", ""), 10);
    if (endNum <= startNum) {
      toast({
        variant: "destructive",
        title: "Erro",
        description: "A hora de fim deve ser posterior à hora de início.",
      });
      return;
    }

    setIsSaving(true);

    const modalitiesStr = selectedModalities.join(" + ");
    const targetStr = selectedTargets.join(" / ");
    const genderStr = selectedGenders.join(" / ");

    let finalName = modalitiesStr;
    if (
      selectedTargets.some((t) => t.toLowerCase() === "misto") &&
      selectedGenders.some((g) => g.toLowerCase() === "misto")
    ) {
      finalName += " Misto";
    } else {
      if (targetStr) finalName += ` ${targetStr}`;
      if (genderStr) finalName += ` ${genderStr}`;
    }

    const data = {
      token,
      name: finalName,
      startTime,
      endTime,
      days: selectedDays,
      modalities: selectedModalities,
      targetAudience: selectedTargets,
      gender: selectedGenders,
      iconType,
      schedule: DAYS_OF_WEEK.filter((d) => selectedDays.includes(d.id))
        .map((d) => d.short)
        .join(", "),
      time: `${startTime}-${endTime}`,
      target: selectedTargets[0],
      ...(instructorId ? { instructorId } : {}),
    };

    try {
      if (editingCategory) {
        await updateCategory({
          ...data,
          id: editingCategory.categoryId,
          instructorId: instructorId ? instructorId : null,
        });
        toast({ title: "Turma atualizada" });
        onSaved(editingCategory.categoryId);
      } else {
        const newId = await createCategory(data);
        toast({ title: "Turma criada" });
        onSaved(newId);
      }
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao salvar",
        description: error instanceof Error ? error.message : "Erro desconhecido",
      });
    } finally {
      setIsSaving(false);
    }
  };

  const modalitiesSection = (
    <FormSection title="Modalidades">
      {defaultModalitiesOnly && (
        <p className="text-sm text-muted-foreground leading-relaxed">
          Escolha quais modalidades a turma padrão oferece na matrícula. Horários continuam sendo
          sincronizados pelo botão de atualizar no detalhe.
        </p>
      )}
      <div className="space-y-3">
        <Label className={fieldLabelClass}>Adicionar nova modalidade</Label>
        <div className="flex items-center gap-3">
          <Input
            placeholder="Ex: Jiu-Jitsu, Boxe..."
            value={newModality}
            onChange={(e) => setNewModality(e.target.value)}
            className="h-11 bg-card border-card-border"
            onKeyDown={(e) => {
              if (e.key === "Enter") {
                e.preventDefault();
                void handleAddModality();
              }
            }}
          />
          <Button
            type="button"
            size="icon"
            onClick={() => void handleAddModality()}
            className="h-11 w-11 shrink-0 bg-orange-500 hover:bg-orange-600"
          >
            <Plus className="w-5 h-5" />
          </Button>
        </div>
      </div>
      <div className="space-y-3">
        <Label className={fieldLabelClass}>Selecione as modalidades da turma</Label>
        <div className="grid grid-cols-2 gap-2.5 max-h-[280px] overflow-y-auto pr-1">
          {(myCT?.modalities || []).length === 0 ? (
            <div className="col-span-2 flex flex-col items-center justify-center py-10 bg-muted/30 border border-dashed border-card-border rounded-2xl gap-3">
              <Layers className="w-10 h-10 text-orange-500/40" />
              <p className="text-xs font-semibold uppercase tracking-wide text-muted-foreground text-center">
                Nenhuma modalidade cadastrada
              </p>
              <Link
                href={ACADEMIA_ROUTES.modalityNovo}
                className="text-xs font-bold text-orange-500 hover:text-orange-400 uppercase tracking-wider"
              >
                Cadastrar modalidade →
              </Link>
            </div>
          ) : (
            myCT?.modalities?.map((mod: string) => {
              const active = selectedModalities.includes(mod);
              return (
                <button
                  key={mod}
                  type="button"
                  onClick={() => {
                    setSelectedModalities(
                      active
                        ? selectedModalities.filter((m) => m !== mod)
                        : [...selectedModalities, mod],
                    );
                  }}
                  className={cn(
                    "flex items-center justify-between px-4 py-4 rounded-xl text-[10px] font-black uppercase tracking-widest",
                    selectedChipClass(active),
                  )}
                >
                  <span>{mod}</span>
                  <div
                    className={cn(
                      "w-5 h-5 rounded-lg flex items-center justify-center",
                      active ? "bg-white text-orange-500" : "bg-muted text-transparent",
                    )}
                  >
                    <Check className="w-3.5 h-3.5" />
                  </div>
                </button>
              );
            })
          )}
        </div>
      </div>
    </FormSection>
  );

  return (
    <>
      <div className="space-y-4">
        {modalitiesSection}

        {!defaultModalitiesOnly && (
          <>
            <FormSection title="Dias da semana">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                {DAYS_OF_WEEK.map((day) => {
                  const active = selectedDays.includes(day.id);
                  return (
                    <button
                      key={day.id}
                      type="button"
                      onClick={() => {
                        setSelectedDays(
                          active
                            ? selectedDays.filter((d) => d !== day.id)
                            : [...selectedDays, day.id],
                        );
                      }}
                      className={cn(
                        "flex items-center justify-between w-full py-3 px-4 rounded-xl text-xs font-semibold uppercase tracking-wide",
                        selectedChipClass(active),
                      )}
                    >
                      {day.label}
                      <Check className={cn("w-4 h-4", active ? "opacity-100" : "opacity-0")} />
                    </button>
                  );
                })}
              </div>
            </FormSection>

            <FormSection title="Horários">
              <div className="space-y-6">
                <div className="space-y-3">
                  <Label className={cn(fieldLabelClass, "flex items-center gap-2")}>
                    <Clock className="w-3.5 h-3.5 text-orange-500" />
                    Início da aula
                  </Label>
                  <div className="grid grid-cols-4 sm:grid-cols-6 gap-2">
                    {TIME_OPTIONS.filter((_, i) => i % 2 === 0)
                      .slice(12, 44)
                      .map((t) => (
                        <button
                          key={t}
                          type="button"
                          onClick={() => setStartTime(t)}
                          className={cn(
                            "py-2.5 rounded-lg text-xs font-semibold",
                            selectedChipClass(startTime === t),
                          )}
                        >
                          {t}
                        </button>
                      ))}
                  </div>
                  <Popover open={openStartTime} onOpenChange={setOpenStartTime}>
                    <PopoverTrigger asChild>
                      <Button
                        variant="outline"
                        className="w-full h-11 justify-between bg-card border-card-border"
                      >
                        {startTime || "Selecionar horário..."}
                        <ChevronDown className="w-4 h-4 opacity-50" />
                      </Button>
                    </PopoverTrigger>
                    <PopoverContent
                      className="w-[var(--radix-popover-trigger-width)] p-0"
                      align="start"
                    >
                      <Command>
                        <CommandInput placeholder="Digite o horário..." />
                        <CommandList className="max-h-[250px]">
                          <CommandEmpty>Nenhum horário encontrado.</CommandEmpty>
                          <CommandGroup>
                            {TIME_OPTIONS.map((t) => (
                              <CommandItem
                                key={t}
                                value={t}
                                onSelect={() => {
                                  setStartTime(t);
                                  setOpenStartTime(false);
                                }}
                              >
                                <Check
                                  className={cn(
                                    "mr-2 h-3 w-3",
                                    startTime === t ? "opacity-100" : "opacity-0",
                                  )}
                                />
                                {t}
                              </CommandItem>
                            ))}
                          </CommandGroup>
                        </CommandList>
                      </Command>
                    </PopoverContent>
                  </Popover>
                </div>

                <div className="space-y-3">
                  <Label className={cn(fieldLabelClass, "flex items-center gap-2")}>
                    <Clock className="w-3.5 h-3.5 text-orange-500" />
                    Término da aula
                  </Label>
                  <div className="grid grid-cols-4 sm:grid-cols-6 gap-2">
                    {TIME_OPTIONS.filter((_, i) => i % 2 === 0)
                      .slice(14, 46)
                      .map((t) => (
                        <button
                          key={t}
                          type="button"
                          onClick={() => setEndTime(t)}
                          className={cn(
                            "py-2.5 rounded-lg text-xs font-semibold",
                            selectedChipClass(endTime === t),
                          )}
                        >
                          {t}
                        </button>
                      ))}
                  </div>
                  <Popover open={openEndTime} onOpenChange={setOpenEndTime}>
                    <PopoverTrigger asChild>
                      <Button
                        variant="outline"
                        className="w-full h-11 justify-between bg-card border-card-border"
                      >
                        {endTime || "Selecionar horário..."}
                        <ChevronDown className="w-4 h-4 opacity-50" />
                      </Button>
                    </PopoverTrigger>
                    <PopoverContent
                      className="w-[var(--radix-popover-trigger-width)] p-0"
                      align="start"
                    >
                      <Command>
                        <CommandInput placeholder="Digite o horário..." />
                        <CommandList className="max-h-[250px]">
                          <CommandEmpty>Nenhum horário encontrado.</CommandEmpty>
                          <CommandGroup>
                            {TIME_OPTIONS.map((t) => (
                              <CommandItem
                                key={t}
                                value={t}
                                onSelect={() => {
                                  setEndTime(t);
                                  setOpenEndTime(false);
                                }}
                              >
                                <Check
                                  className={cn(
                                    "mr-2 h-3 w-3",
                                    endTime === t ? "opacity-100" : "opacity-0",
                                  )}
                                />
                                {t}
                              </CommandItem>
                            ))}
                          </CommandGroup>
                        </CommandList>
                      </Command>
                    </PopoverContent>
                  </Popover>
                </div>
              </div>
            </FormSection>

            <FormSection title="Público-alvo">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                {[...TARGET_AUDIENCES, ...(myCT?.customTargetAudiences || [])].map((t: string) => {
                  const active = selectedTargets.includes(t);
                  return (
                    <button
                      key={t}
                      type="button"
                      onClick={() => {
                        setSelectedTargets(
                          active
                            ? selectedTargets.filter((item) => item !== t)
                            : [...selectedTargets, t],
                        );
                      }}
                      className={cn(
                        "flex items-center justify-between w-full py-3 px-4 rounded-xl text-xs font-semibold uppercase tracking-wide",
                        selectedChipClass(active, "blue"),
                      )}
                    >
                      {t}
                      <Check className={cn("w-4 h-4", active ? "opacity-100" : "opacity-0")} />
                    </button>
                  );
                })}
              </div>
            </FormSection>

            <FormSection title="Gênero">
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-2.5">
                {GENDERS.map((g) => {
                  const active = selectedGenders.includes(g);
                  return (
                    <button
                      key={g}
                      type="button"
                      onClick={() => {
                        setSelectedGenders(
                          active
                            ? selectedGenders.filter((item) => item !== g)
                            : [...selectedGenders, g],
                        );
                      }}
                      className={cn(
                        "flex items-center justify-between w-full py-3 px-4 rounded-xl text-xs font-semibold uppercase tracking-wide",
                        selectedChipClass(active, "purple"),
                      )}
                    >
                      {g}
                      <Check className={cn("w-4 h-4", active ? "opacity-100" : "opacity-0")} />
                    </button>
                  );
                })}
              </div>
            </FormSection>

            <FormSection title="Instrutor e ícone">
              <div className="space-y-3">
                <Label className={fieldLabelClass}>Instrutor responsável</Label>
                <Select
                  value={instructorId || "none"}
                  onValueChange={(v) => setInstructorId(v === "none" ? "" : (v as Id<"members">))}
                >
                  <SelectTrigger className="h-11 bg-card border-card-border">
                    <SelectValue placeholder="Selecione um instrutor (opcional)" />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="none">Nenhum / não definido</SelectItem>
                    {(activeInstructors ?? []).map((inst) => (
                      <SelectItem key={inst._id} value={inst._id}>
                        {inst.name}
                        {inst.specialty ? ` — ${inst.specialty}` : ""}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
              <div className="space-y-3">
                <Label className={fieldLabelClass}>Identidade visual</Label>
                <div className="grid grid-cols-2 sm:grid-cols-3 gap-3">
                  {ICON_OPTIONS.map((icon) => (
                    <button
                      key={icon.id}
                      type="button"
                      onClick={() => setIconType(icon.id)}
                      className={cn(
                        "flex flex-col items-center justify-center gap-3 p-6 rounded-2xl border transition-all",
                        iconType === icon.id
                          ? "bg-orange-500 border-orange-500 text-white shadow-lg shadow-orange-500/20"
                          : "bg-muted/50 border-card-border text-muted-foreground hover:border-orange-500/50",
                      )}
                    >
                      <span className="text-3xl">{icon.emoji}</span>
                      <span className="text-[9px] font-bold uppercase tracking-wider">
                        {icon.label}
                      </span>
                    </button>
                  ))}
                </div>
              </div>
            </FormSection>
          </>
        )}

        <FormPageActions
          cancelHref={cancelHref}
          onSubmit={() => void handleSave()}
          isSaving={isSaving}
          submitLabel={
            defaultModalitiesOnly
              ? "Salvar modalidades"
              : editingCategory
                ? "Salvar alterações"
                : "Criar turma"
          }
        />
      </div>
    </>
  );
}
