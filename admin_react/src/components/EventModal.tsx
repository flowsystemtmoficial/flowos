import { useEffect, useMemo, useRef, useState } from "react";
import { z } from "zod";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { Button } from "@/components/ui/button";
import { Switch } from "@/components/ui/switch";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { Badge } from "@/components/ui/badge";
import { ImageUpload } from "@/components/admin/ImageUpload";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { useToast } from "@/hooks/use-toast";
import { cn } from "@/lib/utils";
import type { Id } from "@convex/_generated/dataModel";
import {
  GraduationCap,
  Trophy,
  Award,
  Globe,
  Lock,
  Trash2,
  ImageIcon,
  Plus,
  X,
  Megaphone,
} from "lucide-react";

const eventTypeSchema = z.enum(["graduation", "tournament", "seminar"]);
const visibilitySchema = z.enum(["internal", "public"]);

const baseSchema = z.object({
  title: z.string().min(3, "Título precisa de pelo menos 3 caracteres."),
  description: z.string().optional(),
  type: eventTypeSchema,
  startsAt: z.number().positive("Data e hora de início obrigatórias."),
  endsAt: z.number().optional(),
  location: z.string().optional(),
  cardEdition: z.string().optional(),
  visibility: visibilitySchema,
  capacity: z.number().int().positive().optional(),
  registrationOpensAt: z.number().optional(),
  registrationClosesAt: z.number().optional(),
  priceCents: z.number().int().nonnegative().optional(),
  allowCoupons: z.boolean().optional(),
  requiresApproval: z.boolean().optional(),
  modalityFilters: z.array(z.string()).optional(),
  categoryFilters: z.array(z.string()).optional(),
  eligibleLevels: z.array(z.string()).optional(),
  targetLevel: z.string().optional(),
});

const TYPE_OPTIONS = [
  {
    value: "graduation" as const,
    label: "Graduação",
    icon: GraduationCap,
    description: "Promoção de faixa/grau",
  },
  {
    value: "tournament" as const,
    label: "Torneio",
    icon: Trophy,
    description: "Campeonato interno ou externo",
  },
  {
    value: "seminar" as const,
    label: "Seminário",
    icon: Award,
    description: "Workshop ou aula especial",
  },
];

function toDateTimeLocal(ts?: number): string {
  if (!ts) return "";
  const d = new Date(ts);
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

function fromDateTimeLocal(value: string): number | undefined {
  if (!value) return undefined;
  const ts = new Date(value).getTime();
  return Number.isFinite(ts) ? ts : undefined;
}

interface EventModalProps {
  open: boolean;
  eventId: Id<"events"> | null;
  onClose: () => void;
  onSaved?: (id: Id<"events">) => void;
}

export function EventModal({ open, eventId, onClose, onSaved }: EventModalProps) {
  const { token } = useAuth();
  const { toast } = useToast();

  const existing = useQuery(api.events.getById, token && eventId ? { token, id: eventId } : "skip");
  const { myCT: unidade, betaFlags } = useCt();
  const couponsEnabled = betaFlags?.couponsEnabled ?? true;
  const categories = useQuery(api.categories.listActiveByCT, token ? { token } : "skip");

  const createEvent = useMutation(api.events.createEvent);
  const updateEvent = useMutation(api.events.updateEvent);

  const [type, setType] = useState<"graduation" | "tournament" | "seminar">("graduation");
  const [title, setTitle] = useState("");
  const [description, setDescription] = useState("");
  const [startsAtStr, setStartsAtStr] = useState("");
  const [endsAtStr, setEndsAtStr] = useState("");
  const [location, setLocation] = useState("");
  const [cardEdition, setCardEdition] = useState("");
  const [visibility, setVisibility] = useState<"internal" | "public">("internal");
  const [capacityStr, setCapacityStr] = useState("");
  const [registrationOpensAtStr, setRegistrationOpensAtStr] = useState("");
  const [registrationClosesAtStr, setRegistrationClosesAtStr] = useState("");
  const [priceReaisStr, setPriceReaisStr] = useState("");
  const [allowCoupons, setAllowCoupons] = useState(false);
  const [requiresApproval, setRequiresApproval] = useState(false);
  const [selectedModalities, setSelectedModalities] = useState<Set<string>>(new Set());
  const [selectedCategoryIds, setSelectedCategoryIds] = useState<Set<string>>(new Set());
  const [targetLevel, setTargetLevel] = useState("");
  const [eligibleLevelsStr, setEligibleLevelsStr] = useState("");
  const [coverStorageId, setCoverStorageId] = useState<string>("");
  // `null` = herda dos patrocinadores padrão do Unidade; array (mesmo vazio) =
  // sobrescreve para este evento.
  const [sponsorOverrides, setSponsorOverrides] = useState<Array<{
    name?: string;
    storageId: string;
  }> | null>(null);
  const [isSaving, setIsSaving] = useState(false);

  // Garante que os campos do formulário sejam preenchidos apenas UMA vez por
  // abertura do modal. Sem isso, qualquer mudança na referência de `existing`
  // (Convex push reativo após salvar, reconexão WebSocket, etc.) dispararia o
  // useEffect novamente e SOBRESCREVERIA os valores que o usuário acabou de
  // digitar — fazendo parecer que campos como "Início das inscrições" não
  // foram salvos.
  const hydratedForRef = useRef<string | null>(null);

  const ctModalities = unidade?.modalities ?? [];

  const reset = () => {
    setType("graduation");
    setTitle("");
    setDescription("");
    setStartsAtStr("");
    setEndsAtStr("");
    setLocation("");
    setCardEdition("");
    setVisibility("internal");
    setCapacityStr("");
    setRegistrationOpensAtStr("");
    setRegistrationClosesAtStr("");
    setPriceReaisStr("");
    setAllowCoupons(false);
    setRequiresApproval(false);
    setSelectedModalities(new Set());
    setSelectedCategoryIds(new Set());
    setTargetLevel("");
    setEligibleLevelsStr("");
    setCoverStorageId("");
    setSponsorOverrides(null);
  };

  useEffect(() => {
    if (!open) {
      hydratedForRef.current = null;
      return;
    }
    if (!eventId) {
      if (hydratedForRef.current !== "__new__") {
        reset();
        hydratedForRef.current = "__new__";
      }
      return;
    }
    if (existing && hydratedForRef.current !== String(eventId)) {
      setType(existing.type);
      setTitle(existing.title);
      setDescription(existing.description ?? "");
      setStartsAtStr(toDateTimeLocal(existing.startsAt));
      setEndsAtStr(toDateTimeLocal(existing.endsAt));
      setLocation(existing.location ?? "");
      setCardEdition(existing.cardEdition ?? "");
      setVisibility(existing.visibility);
      setCapacityStr(existing.capacity ? String(existing.capacity) : "");
      setRegistrationOpensAtStr(toDateTimeLocal(existing.registrationOpensAt));
      setRegistrationClosesAtStr(toDateTimeLocal(existing.registrationClosesAt));
      setPriceReaisStr(
        existing.priceCents ? (existing.priceCents / 100).toFixed(2).replace(".", ",") : "",
      );
      setAllowCoupons(existing.allowCoupons ?? false);
      setRequiresApproval(existing.requiresApproval ?? false);
      setSelectedModalities(new Set(existing.modalityFilters ?? []));
      setSelectedCategoryIds(
        new Set((existing.categoryFilters ?? []).map((id: Id<"categories">) => String(id))),
      );
      setTargetLevel(existing.targetLevel ?? "");
      setEligibleLevelsStr((existing.eligibleLevels ?? []).join(", "));
      setCoverStorageId(existing.coverStorageId ? String(existing.coverStorageId) : "");
      setSponsorOverrides(
        existing.sponsorOverrides
          ? existing.sponsorOverrides.map((s: { name?: string; storageId: string }) => ({
              name: s.name,
              storageId: String(s.storageId),
            }))
          : null,
      );
      hydratedForRef.current = String(eventId);
    }
  }, [open, eventId, existing]);

  const toggleModality = (m: string) => {
    setSelectedModalities((prev) => {
      const next = new Set(prev);
      if (next.has(m)) next.delete(m);
      else next.add(m);
      return next;
    });
  };

  const toggleCategory = (id: string) => {
    setSelectedCategoryIds((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  };

  const computedPriceCents = useMemo(() => {
    if (!priceReaisStr.trim()) return undefined;
    const normalized = priceReaisStr.replace(/\s/g, "").replace(",", ".");
    const value = Number(normalized);
    if (!Number.isFinite(value) || value < 0) return undefined;
    return Math.round(value * 100);
  }, [priceReaisStr]);

  const handleSave = async () => {
    if (!token) return;
    const startsAt = fromDateTimeLocal(startsAtStr);
    const endsAt = fromDateTimeLocal(endsAtStr);

    const result = baseSchema.safeParse({
      title: title.trim(),
      description: description.trim() || undefined,
      type,
      startsAt: startsAt ?? 0,
      endsAt,
      location: location.trim() || undefined,
      cardEdition: type === "tournament" && cardEdition.trim() ? cardEdition.trim() : undefined,
      visibility,
      capacity: capacityStr.trim() ? Number(capacityStr) : undefined,
      registrationOpensAt: fromDateTimeLocal(registrationOpensAtStr),
      registrationClosesAt: fromDateTimeLocal(registrationClosesAtStr),
      priceCents: computedPriceCents,
      allowCoupons,
      requiresApproval,
      modalityFilters: selectedModalities.size > 0 ? [...selectedModalities] : undefined,
      categoryFilters: selectedCategoryIds.size > 0 ? [...selectedCategoryIds] : undefined,
      eligibleLevels:
        type === "graduation" && eligibleLevelsStr.trim()
          ? eligibleLevelsStr
              .split(/[,;]/)
              .map((s) => s.trim())
              .filter(Boolean)
          : undefined,
      targetLevel: type === "graduation" && targetLevel.trim() ? targetLevel.trim() : undefined,
    });

    if (!result.success) {
      const first = result.error.issues[0];
      toast({
        variant: "destructive",
        title: "Verifique os dados",
        description: first?.message ?? "Dados inválidos.",
      });
      return;
    }

    if (endsAt && startsAt && endsAt < startsAt) {
      toast({
        variant: "destructive",
        title: "Término antes do início",
        description: "A data de término precisa ser depois do início.",
      });
      return;
    }

    setIsSaving(true);
    try {
      const sponsorOverridesPayload =
        sponsorOverrides === null
          ? undefined
          : sponsorOverrides
              .filter((s) => s.storageId)
              .map((s) => ({
                name: s.name?.trim() ? s.name.trim() : undefined,
                storageId: s.storageId as Id<"_storage">,
              }));

      if (eventId) {
        await updateEvent({
          token,
          id: eventId,
          title: result.data.title,
          description: result.data.description,
          startsAt: result.data.startsAt,
          endsAt: result.data.endsAt,
          location: result.data.location,
          cardEdition: result.data.cardEdition,
          coverStorageId: coverStorageId ? (coverStorageId as Id<"_storage">) : undefined,
          visibility: result.data.visibility,
          capacity: result.data.capacity,
          registrationOpensAt: result.data.registrationOpensAt,
          registrationClosesAt: result.data.registrationClosesAt,
          priceCents: result.data.priceCents ?? 0,
          allowCoupons: result.data.allowCoupons,
          requiresApproval: result.data.requiresApproval,
          modalityFilters: result.data.modalityFilters,
          categoryFilters: result.data.categoryFilters as Id<"categories">[] | undefined,
          eligibleLevels: result.data.eligibleLevels,
          targetLevel: result.data.targetLevel,
          sponsorOverrides: sponsorOverridesPayload,
        });
        toast({ title: "Evento atualizado" });
        onSaved?.(eventId);
      } else {
        const id = await createEvent({
          token,
          type: result.data.type,
          title: result.data.title,
          description: result.data.description,
          startsAt: result.data.startsAt,
          endsAt: result.data.endsAt,
          location: result.data.location,
          cardEdition: result.data.cardEdition,
          coverStorageId: coverStorageId ? (coverStorageId as Id<"_storage">) : undefined,
          visibility: result.data.visibility,
          capacity: result.data.capacity,
          registrationOpensAt: result.data.registrationOpensAt,
          registrationClosesAt: result.data.registrationClosesAt,
          priceCents: result.data.priceCents,
          allowCoupons: result.data.allowCoupons,
          requiresApproval: result.data.requiresApproval,
          modalityFilters: result.data.modalityFilters,
          categoryFilters: result.data.categoryFilters as Id<"categories">[] | undefined,
          eligibleLevels: result.data.eligibleLevels,
          targetLevel: result.data.targetLevel,
          sponsorOverrides: sponsorOverridesPayload,
        });
        toast({
          title: "Evento criado",
          description: "Está em rascunho — publique quando estiver pronto.",
        });
        onSaved?.(id);
      }
      onClose();
    } catch (e: any) {
      toast({
        variant: "destructive",
        title: "Erro ao salvar",
        description: e.message ?? String(e),
      });
    } finally {
      setIsSaving(false);
    }
  };

  const isGraduation = type === "graduation";
  const isTournament = type === "tournament";

  return (
    <Dialog open={open} onOpenChange={(v) => !v && onClose()}>
      <DialogContent className="max-w-3xl max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle className="text-xl">{eventId ? "Editar evento" : "Novo evento"}</DialogTitle>
          <DialogDescription>
            Configure o tipo, data, preço e quem pode se inscrever.
          </DialogDescription>
        </DialogHeader>

        <div className="grid gap-5 py-2">
          {!eventId && (
            <div>
              <Label className="text-xs font-bold uppercase tracking-wider text-muted-foreground mb-2 block">
                Tipo de evento
              </Label>
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-2">
                {TYPE_OPTIONS.map((opt) => {
                  const Icon = opt.icon;
                  const active = type === opt.value;
                  return (
                    <button
                      key={opt.value}
                      type="button"
                      onClick={() => setType(opt.value)}
                      className={cn(
                        "p-3 rounded-xl border text-left transition-all",
                        active
                          ? "bg-orange-500/10 border-orange-500/40 ring-1 ring-orange-500/30"
                          : "bg-card border-card-border hover:border-primary/40",
                      )}
                    >
                      <Icon
                        className={cn(
                          "w-5 h-5 mb-1.5",
                          active ? "text-orange-500" : "text-muted-foreground",
                        )}
                      />
                      <div className="text-sm font-bold text-foreground">{opt.label}</div>
                      <div className="text-[11px] text-muted-foreground">{opt.description}</div>
                    </button>
                  );
                })}
              </div>
            </div>
          )}

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div className="sm:col-span-2">
              <Label htmlFor="event-title">Título *</Label>
              <Input
                id="event-title"
                value={title}
                onChange={(e) => setTitle(e.target.value)}
                placeholder="Ex.: Graduação de inverno 2026"
              />
            </div>
            <div className="sm:col-span-2">
              <Label htmlFor="event-description">Descrição</Label>
              <Textarea
                id="event-description"
                value={description}
                onChange={(e) => setDescription(e.target.value)}
                placeholder="Detalhes do evento, programação, requisitos…"
                rows={3}
              />
            </div>

            <div className="sm:col-span-2">
              <div className="flex items-center justify-between mb-2">
                <Label className="flex items-center gap-1.5">
                  <ImageIcon className="w-3.5 h-3.5 text-muted-foreground" />
                  Capa do evento
                </Label>
                {coverStorageId && (
                  <button
                    type="button"
                    onClick={() => setCoverStorageId("")}
                    className="inline-flex items-center gap-1 text-[11px] font-semibold text-red-400 hover:text-red-300 transition-colors"
                  >
                    <Trash2 className="w-3 h-3" />
                    Remover capa
                  </button>
                )}
              </div>
              <ImageUpload
                value={coverStorageId}
                onChange={setCoverStorageId}
                aspectRatio="video"
                className="aspect-video w-full"
              />
              <p className="text-[11px] text-muted-foreground mt-1.5">
                Recomendado: imagem horizontal (16:9) com pelo menos 1280×720px. Aparece na landing
                pública e no card do evento.
              </p>
            </div>

            <div className="sm:col-span-2">
              <div className="flex items-center justify-between mb-2 flex-wrap gap-2">
                <Label className="flex items-center gap-1.5">
                  <Megaphone className="w-3.5 h-3.5 text-muted-foreground" />
                  Patrocinadores deste evento
                </Label>
                <div className="flex items-center gap-2">
                  {sponsorOverrides !== null && (
                    <button
                      type="button"
                      onClick={() => setSponsorOverrides(null)}
                      className="text-[11px] font-semibold text-muted-foreground hover:text-foreground transition-colors"
                    >
                      Usar padrão do Unidade
                    </button>
                  )}
                  <Button
                    type="button"
                    size="sm"
                    variant="outline"
                    onClick={() =>
                      setSponsorOverrides((prev) => [...(prev ?? []), { name: "", storageId: "" }])
                    }
                    className="h-7 px-2 text-[11px] border-orange-500/30 text-orange-500 hover:bg-orange-500/10"
                  >
                    <Plus className="w-3 h-3 mr-1" />
                    Adicionar
                  </Button>
                </div>
              </div>
              <p className="text-[11px] text-muted-foreground mb-2">
                {sponsorOverrides === null
                  ? "Usando os patrocinadores padrão do Unidade. Adicione abaixo para sobrescrever apenas neste evento."
                  : "Estes patrocinadores substituem os padrões do Unidade no rodapé dos cards de duelo deste torneio."}
              </p>
              {sponsorOverrides && sponsorOverrides.length > 0 && (
                <div className="grid grid-cols-2 sm:grid-cols-3 gap-3">
                  {sponsorOverrides.map((sponsor, idx) => (
                    <div
                      key={idx}
                      className="rounded-xl border border-card-border bg-card/60 p-2.5 flex flex-col gap-2"
                    >
                      <div className="aspect-square">
                        <ImageUpload
                          value={sponsor.storageId}
                          onChange={(newId) =>
                            setSponsorOverrides((prev) =>
                              (prev ?? []).map((s, i) =>
                                i === idx ? { ...s, storageId: newId } : s,
                              ),
                            )
                          }
                          aspectRatio="square"
                          className="h-full w-full"
                        />
                      </div>
                      <Input
                        value={sponsor.name || ""}
                        onChange={(e) =>
                          setSponsorOverrides((prev) =>
                            (prev ?? []).map((s, i) =>
                              i === idx ? { ...s, name: e.target.value } : s,
                            ),
                          )
                        }
                        placeholder="Nome (opcional)"
                        className="h-8 text-xs"
                      />
                      <button
                        type="button"
                        onClick={() =>
                          setSponsorOverrides((prev) => (prev ?? []).filter((_, i) => i !== idx))
                        }
                        className="inline-flex items-center gap-1 text-[11px] font-semibold text-red-400 hover:text-red-300 transition-colors self-start"
                      >
                        <X className="w-3 h-3" />
                        Remover
                      </button>
                    </div>
                  ))}
                </div>
              )}
            </div>

            <div>
              <Label htmlFor="event-startsAt">Início *</Label>
              <Input
                id="event-startsAt"
                type="datetime-local"
                value={startsAtStr}
                onChange={(e) => setStartsAtStr(e.target.value)}
              />
            </div>
            <div>
              <Label htmlFor="event-endsAt">Término</Label>
              <Input
                id="event-endsAt"
                type="datetime-local"
                value={endsAtStr}
                onChange={(e) => setEndsAtStr(e.target.value)}
              />
            </div>

            <div className="sm:col-span-2">
              <Label htmlFor="event-location">Local</Label>
              <Input
                id="event-location"
                value={location}
                onChange={(e) => setLocation(e.target.value)}
                placeholder="Ex.: Sede principal — Rua das Artes Marciais, 123"
              />
            </div>

            <div>
              <Label>Visibilidade *</Label>
              <Select
                value={visibility}
                onValueChange={(v) => setVisibility(v as "internal" | "public")}
              >
                <SelectTrigger>
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="internal">
                    <span className="inline-flex items-center gap-2">
                      <Lock className="w-3.5 h-3.5" /> Interno (só alunos do Unidade)
                    </span>
                  </SelectItem>
                  <SelectItem value="public">
                    <span className="inline-flex items-center gap-2">
                      <Globe className="w-3.5 h-3.5" /> Público (landing page)
                    </span>
                  </SelectItem>
                </SelectContent>
              </Select>
            </div>

            <div>
              <Label htmlFor="event-capacity">Capacidade máxima</Label>
              <Input
                id="event-capacity"
                type="number"
                min={1}
                value={capacityStr}
                onChange={(e) => setCapacityStr(e.target.value)}
                placeholder="Deixe vazio para ilimitado"
              />
            </div>

            <div>
              <Label htmlFor="event-regOpens">Início das inscrições</Label>
              <Input
                id="event-regOpens"
                type="datetime-local"
                value={registrationOpensAtStr}
                onChange={(e) => setRegistrationOpensAtStr(e.target.value)}
              />
            </div>
            <div>
              <Label htmlFor="event-regCloses">Fim das inscrições</Label>
              <Input
                id="event-regCloses"
                type="datetime-local"
                value={registrationClosesAtStr}
                onChange={(e) => setRegistrationClosesAtStr(e.target.value)}
              />
            </div>

            <div>
              <Label htmlFor="event-price">Preço (R$)</Label>
              <Input
                id="event-price"
                value={priceReaisStr}
                onChange={(e) => setPriceReaisStr(e.target.value)}
                placeholder="0,00 = gratuito"
              />
              <p className="text-[11px] text-muted-foreground mt-1">
                Pagamento via Stripe. Deixe vazio para evento gratuito.
              </p>
            </div>

            <div className="flex flex-col gap-2">
              <div className="flex items-center justify-between border border-card-border rounded-lg px-3 py-2 bg-card">
                <Label
                  htmlFor="event-coupons"
                  className={couponsEnabled ? "cursor-pointer" : "cursor-not-allowed opacity-60"}
                >
                  Aceitar cupons
                  {!couponsEnabled && (
                    <span className="block text-[10px] font-normal text-muted-foreground normal-case tracking-normal mt-0.5">
                      Ative cupons em Gestão de cupons
                    </span>
                  )}
                </Label>
                <Switch
                  id="event-coupons"
                  checked={allowCoupons}
                  disabled={!couponsEnabled}
                  onCheckedChange={setAllowCoupons}
                />
              </div>
              <div className="flex items-center justify-between border border-card-border rounded-lg px-3 py-2 bg-card">
                <Label htmlFor="event-approval" className="cursor-pointer">
                  Exigir aprovação manual
                </Label>
                <Switch
                  id="event-approval"
                  checked={requiresApproval}
                  onCheckedChange={setRequiresApproval}
                />
              </div>
            </div>
          </div>

          {ctModalities.length > 0 && (
            <div>
              <Label className="text-xs font-bold uppercase tracking-wider text-muted-foreground mb-2 block">
                Modalidades elegíveis
              </Label>
              <p className="text-[11px] text-muted-foreground mb-2">
                Vazio = todos. Marque para restringir a modalidades específicas.
              </p>
              <div className="flex flex-wrap gap-2">
                {ctModalities.map((m: string) => (
                  <button
                    key={m}
                    type="button"
                    onClick={() => toggleModality(m)}
                    className={cn(
                      "px-3 py-1.5 rounded-lg text-xs font-semibold border transition-all",
                      selectedModalities.has(m)
                        ? "bg-primary text-white border-primary"
                        : "bg-card text-muted-foreground border-card-border hover:border-primary/40",
                    )}
                  >
                    {m}
                  </button>
                ))}
              </div>
            </div>
          )}

          {categories && categories.length > 0 && (
            <div>
              <Label className="text-xs font-bold uppercase tracking-wider text-muted-foreground mb-2 block">
                Turmas elegíveis
              </Label>
              <p className="text-[11px] text-muted-foreground mb-2">
                Vazio = todas. Marque para restringir a turmas específicas.
              </p>
              <div className="flex flex-wrap gap-2">
                {categories.map((c: any) => (
                  <button
                    key={c._id}
                    type="button"
                    onClick={() => toggleCategory(String(c._id))}
                    className={cn(
                      "px-3 py-1.5 rounded-lg text-xs font-semibold border transition-all",
                      selectedCategoryIds.has(String(c._id))
                        ? "bg-primary text-white border-primary"
                        : "bg-card text-muted-foreground border-card-border hover:border-primary/40",
                    )}
                  >
                    {c.name ?? c.categoryName ?? "Turma"}
                  </button>
                ))}
              </div>
            </div>
          )}

          {isGraduation && (
            <div className="rounded-xl border border-orange-500/20 bg-orange-500/5 p-4 space-y-3">
              <p className="text-xs font-bold uppercase tracking-wider text-orange-400 flex items-center gap-2">
                <GraduationCap className="w-4 h-4" /> Configuração de graduação
              </p>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div>
                  <Label htmlFor="event-targetLevel">Faixa/Nível alvo</Label>
                  <Input
                    id="event-targetLevel"
                    value={targetLevel}
                    onChange={(e) => setTargetLevel(e.target.value)}
                    placeholder="Ex.: Faixa azul"
                  />
                </div>
                <div>
                  <Label htmlFor="event-eligibleLevels">Faixas/Níveis elegíveis</Label>
                  <Input
                    id="event-eligibleLevels"
                    value={eligibleLevelsStr}
                    onChange={(e) => setEligibleLevelsStr(e.target.value)}
                    placeholder="branca, branca c/ grau (separe com vírgulas)"
                  />
                </div>
              </div>
            </div>
          )}

          {isTournament && (
            <div className="rounded-xl border border-amber-500/20 bg-amber-500/5 p-4 space-y-3">
              <p className="text-xs font-bold uppercase tracking-wider text-amber-400 flex items-center gap-2">
                <Trophy className="w-4 h-4" /> Torneio
              </p>
              <p className="text-xs text-muted-foreground">
                Os inscritos poderão informar divisão e peso na inscrição. O chaveamento e os
                resultados ficam disponíveis na página de detalhes do evento após a publicação.
              </p>
              <div>
                <Label htmlFor="event-cardEdition">Edição (card de duelo)</Label>
                <Input
                  id="event-cardEdition"
                  value={cardEdition}
                  onChange={(e) => setCardEdition(e.target.value)}
                  placeholder="Ex.: 2ª edição"
                />
                <p className="text-[11px] text-muted-foreground mt-1">
                  Aparece no cabeçalho do card de duelo, abaixo do título do evento.
                </p>
              </div>
            </div>
          )}
        </div>

        <DialogFooter className="gap-2">
          <Button variant="ghost" onClick={onClose} disabled={isSaving}>
            Cancelar
          </Button>
          <Button onClick={handleSave} disabled={isSaving}>
            {isSaving ? "Salvando…" : eventId ? "Salvar" : "Criar evento"}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
