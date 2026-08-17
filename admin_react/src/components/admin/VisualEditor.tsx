import { useState, useEffect, useRef, useCallback } from "react";
import { useHistory } from "@/hooks/use-history";
import { EditableText } from "./EditableText";
import { ImageUpload } from "./ImageUpload";
import { LandingImage } from "../landing/LandingImage";
import heroImg from "@/assets/landing/hero.jpg";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { Link } from "wouter";
import { ACADEMIA_ROUTES } from "@/lib/academiaRoutes";
import { MARKETING_ROUTES } from "@/lib/marketingRoutes";
import { MobileSubPageHeader } from "@/components/layout/MobileSubPageHeader";
import {
  Undo2,
  Redo2,
  Check,
  X,
  Plus,
  Trash2,
  Globe,
  MousePointer2,
  Trophy,
  Dumbbell,
  Users,
  ShieldCheck,
  Star,
  Target,
  Zap,
  Heart,
  ExternalLink,
  Layers,
  Loader2,
  ImageIcon,
  UsersRound,
} from "lucide-react";
import { cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";
import { isActiveStudentsStat, isYearsSinceFoundedStat, type HeroStat } from "@/lib/landingStats";
import type { VisualEditorLandingData } from "@/lib/buildVisualEditorInitialData";

// Icon mapping for features
const iconMap: Record<string, any> = {
  Trophy,
  Dumbbell,
  Users,
  ShieldCheck,
  Star,
  Target,
  Zap,
  Heart,
};

// Types based on the schema
type LandingPageData = VisualEditorLandingData;

type SaveStatus = "idle" | "saving" | "saved" | "error";

function SaveStatusBadge({ status }: { status: SaveStatus }) {
  if (status === "idle") return null;

  return (
    <span
      className={cn(
        "inline-flex items-center gap-1 text-[11px] font-semibold shrink-0",
        status === "saving" && "text-muted-foreground",
        status === "saved" && "text-emerald-400",
        status === "error" && "text-red-400",
      )}
    >
      {status === "saving" && (
        <>
          <Loader2 className="w-3 h-3 animate-spin" />
          Publicando
        </>
      )}
      {status === "saved" && (
        <>
          <Check className="w-3 h-3" />
          Publicado
        </>
      )}
      {status === "error" && "Erro ao publicar"}
    </span>
  );
}

interface VisualEditorProps {
  initialData: LandingPageData;
  onSave: (data: LandingPageData) => Promise<void>;
  onCancel: () => void;
  previewUrl?: string;
  ctName?: string;
  foundedYear?: number;
}

function SectionLabel({
  children,
  icon: Icon,
}: {
  children: React.ReactNode;
  icon: React.ComponentType<{ className?: string }>;
}) {
  return (
    <div className="sticky top-0 z-30 flex items-center gap-2 px-4 sm:px-6 py-3 bg-card/95 backdrop-blur-md border-b border-card-border">
      <div className="p-1.5 rounded-lg bg-orange-500/10 border border-orange-500/20">
        <Icon className="w-3.5 h-3.5 text-orange-500" />
      </div>
      <span className="text-[10px] font-black text-foreground uppercase tracking-widest">
        {children}
      </span>
    </div>
  );
}

export function VisualEditor({
  initialData,
  onSave,
  onCancel,
  previewUrl,
  ctName,
  foundedYear,
}: VisualEditorProps) {
  const { state, set, undo, redo, canUndo, canRedo, reset } =
    useHistory<LandingPageData>(initialData);
  const [saveStatus, setSaveStatus] = useState<SaveStatus>("idle");
  const [isHydrated, setIsHydrated] = useState(false);
  const { toast } = useToast();

  const skipAutoSaveRef = useRef(true);
  const saveTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const savedStatusTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const saveInFlightRef = useRef(false);
  const pendingSaveRef = useRef(false);

  useEffect(() => {
    if (!canUndo) {
      reset(initialData);
      setIsHydrated(true);
    }
  }, [initialData, canUndo, reset]);

  const runAutoSave = useCallback(async () => {
    if (!canUndo) return;

    if (saveInFlightRef.current) {
      pendingSaveRef.current = true;
      return;
    }

    saveInFlightRef.current = true;
    setSaveStatus("saving");

    try {
      await onSave(state);
      reset(state);
      setSaveStatus("saved");
      if (savedStatusTimerRef.current) clearTimeout(savedStatusTimerRef.current);
      savedStatusTimerRef.current = setTimeout(() => setSaveStatus("idle"), 2000);
    } catch (error: unknown) {
      setSaveStatus("error");
      const message =
        error instanceof Error ? error.message : "Não foi possível publicar as alterações.";
      toast({
        variant: "destructive",
        title: "Erro ao publicar",
        description: message,
      });
    } finally {
      saveInFlightRef.current = false;
      if (pendingSaveRef.current) {
        pendingSaveRef.current = false;
        if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
        saveTimerRef.current = setTimeout(() => {
          void runAutoSave();
        }, 400);
      }
    }
  }, [canUndo, state, onSave, reset, toast]);

  useEffect(() => {
    if (!isHydrated) return;

    if (skipAutoSaveRef.current) {
      skipAutoSaveRef.current = false;
      return;
    }

    if (!canUndo) return;

    if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
    saveTimerRef.current = setTimeout(() => {
      void runAutoSave();
    }, 800);

    return () => {
      if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
    };
  }, [state, canUndo, isHydrated, runAutoSave]);

  useEffect(
    () => () => {
      if (savedStatusTimerRef.current) clearTimeout(savedStatusTimerRef.current);
    },
    [],
  );

  // Helper functions for complex state updates
  const updateHero = (updates: Partial<LandingPageData["hero"]>) => {
    set({ ...state, hero: { ...state.hero, ...updates } });
  };

  const updateAbout = (updates: Partial<LandingPageData["about"]>) => {
    set({ ...state, about: { ...state.about, ...updates } });
  };

  const updateFeature = (
    index: number,
    updates: Partial<{ title: string; description: string; icon: string }>,
  ) => {
    const newFeatures = [...(state.about.features || [])];
    if (newFeatures[index]) {
      newFeatures[index] = { ...newFeatures[index], ...updates };
      updateAbout({ features: newFeatures });
    }
  };

  const addFeature = () => {
    const newFeatures = [...(state.about.features || [])];
    newFeatures.push({ title: "Nova Característica", description: "Descrição...", icon: "Trophy" });
    updateAbout({ features: newFeatures });
  };

  const removeFeature = (index: number) => {
    updateAbout({ features: (state.about.features || []).filter((_, i) => i !== index) });
  };

  const updateStat = (index: number, updates: Partial<HeroStat>) => {
    const newStats = [...state.hero.stats];
    const current = newStats[index];
    if ((isActiveStudentsStat(current) || isYearsSinceFoundedStat(current)) && "value" in updates) {
      return;
    }
    newStats[index] = { ...current, ...updates };
    updateHero({ stats: newStats });
  };

  const addStat = () => {
    const currentStats = state.hero.stats || [];
    updateHero({
      stats: [...currentStats, { value: "0", label: `Novo Dado ${currentStats.length + 1}` }],
    });
  };

  const removeStat = (index: number) => {
    updateHero({ stats: state.hero.stats.filter((_, i) => i !== index) });
  };

  const undoRedoControls = (
    <div className="flex items-center gap-1 rounded-xl border border-card-border bg-muted/20 p-0.5">
      <Button
        variant="ghost"
        size="icon"
        onClick={undo}
        disabled={!canUndo}
        className="h-8 w-8 text-muted-foreground hover:text-foreground"
        title="Desfazer"
      >
        <Undo2 className="w-4 h-4" />
      </Button>
      <Button
        variant="ghost"
        size="icon"
        onClick={redo}
        disabled={!canRedo}
        className="h-8 w-8 text-muted-foreground hover:text-foreground"
        title="Refazer"
      >
        <Redo2 className="w-4 h-4" />
      </Button>
    </div>
  );

  return (
    <div className="flex flex-col h-full bg-background">
      <MobileSubPageHeader
        title="Editor do site"
        backHref={MARKETING_ROUTES.base}
        className="mx-0 mt-0 mb-0"
        rightSlot={<SaveStatusBadge status={saveStatus} />}
      />

      {/* Toolbar */}
      <div className="shrink-0 flex flex-col md:flex-row md:items-center justify-between gap-3 px-4 sm:px-6 py-3 sm:py-4 bg-card border-b border-card-border shadow-card card-accent-top z-50">
        <div className="hidden md:flex flex-wrap items-center gap-3 min-w-0">
          <div className="flex items-center gap-3 pr-3 sm:pr-4 border-r border-card-border shrink-0">
            <div className="p-2 icon-gradient-orange rounded-xl border border-orange-500/20">
              <Globe className="w-4 h-4 text-orange-500" />
            </div>
            <div className="min-w-0">
              <p className="text-sm font-bold text-foreground leading-tight">Editor do site</p>
              {ctName && (
                <p className="text-[10px] text-muted-foreground truncate max-w-[160px] sm:max-w-[220px]">
                  {ctName}
                </p>
              )}
            </div>
          </div>

          {undoRedoControls}

          <Badge
            variant="outline"
            className="bg-card border-card-border font-medium text-[10px] uppercase tracking-wider"
          >
            <MousePointer2 className="w-3 h-3 mr-1.5 text-orange-500" />
            Clique duplo para editar
          </Badge>
        </div>

        <div className="flex md:hidden items-center justify-between gap-2">
          {undoRedoControls}
          {previewUrl && (
            <Button
              variant="outline"
              size="sm"
              className="h-9 border-card-border bg-card/60 text-xs font-semibold"
              asChild
            >
              <a href={previewUrl} target="_blank" rel="noopener noreferrer">
                <ExternalLink className="w-3.5 h-3.5 mr-1.5" />
                Ver site
              </a>
            </Button>
          )}
        </div>

        <div className="hidden md:flex flex-wrap items-center gap-2 shrink-0">
          {previewUrl && (
            <Button
              variant="outline"
              size="sm"
              className="h-9 border-card-border bg-card/60 text-xs font-semibold"
              asChild
            >
              <a href={previewUrl} target="_blank" rel="noopener noreferrer">
                <ExternalLink className="w-3.5 h-3.5 mr-1.5" />
                Ver site
              </a>
            </Button>
          )}
          <Link href={ACADEMIA_ROUTES.modalidades}>
            <Button
              variant="outline"
              size="sm"
              className="h-9 border-card-border bg-card/60 text-xs font-semibold"
            >
              <Layers className="w-3.5 h-3.5 mr-1.5" />
              Modalidades
            </Button>
          </Link>
          <Button
            variant="ghost"
            size="sm"
            onClick={onCancel}
            className="h-9 text-muted-foreground hover:text-foreground font-semibold"
          >
            <X className="w-4 h-4 mr-1.5" />
            Sair
          </Button>
          <SaveStatusBadge status={saveStatus} />
        </div>
      </div>

      {/* Preview */}
      <div className="flex-1 overflow-y-auto scrollbar-hide bg-muted/20">
        <div className="max-w-[1400px] mx-auto bg-background text-foreground min-h-full shadow-2xl border-x border-card-border">
          <section>
            <SectionLabel icon={Globe}>Hero — capa do site</SectionLabel>
            <div className="relative min-h-[700px] flex items-center overflow-hidden bg-black">
              <div className="absolute inset-0 z-0">
                <LandingImage
                  src={state.hero.backgroundImageId || state.hero.backgroundImage}
                  alt="Hero Background"
                  fallback={heroImg}
                  className="w-full h-full object-cover opacity-60"
                />
              </div>

              <div className="relative z-20 container mx-auto px-10 py-20 pointer-events-none">
                <div className="max-w-3xl space-y-8 pointer-events-auto">
                  <div className="inline-flex items-center gap-2 px-4 py-2 rounded-full bg-primary/10 border border-primary/30 text-primary text-xs font-bold uppercase tracking-[0.3em] mb-4">
                    <span className="w-1.5 h-1.5 rounded-full bg-primary animate-pulse" />
                    <EditableText
                      value={state.hero.tagline || ""}
                      onChange={(val) => updateHero({ tagline: val })}
                      className="bg-transparent border-none p-0 hover:outline-none"
                    />
                  </div>

                  <EditableText
                    tagName="h1"
                    value={state.hero.title}
                    onChange={(val) => updateHero({ title: val })}
                    multiline
                    className="text-3xl md:text-5xl font-black text-white uppercase leading-relaxed tracking-tighter mb-4 block"
                  />
                  <EditableText
                    tagName="p"
                    value={state.hero.subtitle}
                    onChange={(val) => updateHero({ subtitle: val })}
                    multiline
                    className="text-xl text-muted-foreground max-w-xl leading-relaxed block"
                  />

                  {/* Stats */}
                  <div className="flex flex-wrap gap-12 pt-10 border-t border-border/60">
                    {state.hero.stats.map((stat, i) => {
                      const isAuto = isActiveStudentsStat(stat) || isYearsSinceFoundedStat(stat);
                      return (
                        <div key={i} className="group relative">
                          <div className="flex flex-col">
                            {isAuto && (
                              <Badge
                                variant="outline"
                                className="mb-2 w-fit text-[10px] uppercase tracking-widest bg-emerald-500/10 border-emerald-500/25 text-emerald-400"
                              >
                                Automático
                              </Badge>
                            )}
                            <EditableText
                              value={stat.value}
                              onChange={(val) => updateStat(i, { value: val })}
                              className={cn(
                                "text-4xl font-bold text-orange-500",
                                isAuto && "opacity-90 cursor-default",
                              )}
                              disabled={isAuto}
                            />
                            <EditableText
                              value={stat.label}
                              onChange={(val) => updateStat(i, { label: val })}
                              className="text-xs uppercase tracking-widest text-muted-foreground"
                            />
                            {isAuto && (
                              <span className="mt-1 text-[10px] text-muted-foreground">
                                Atualizado automaticamente pelo sistema
                              </span>
                            )}
                          </div>
                          <Button
                            variant="ghost"
                            size="icon"
                            onClick={() => removeStat(i)}
                            className="absolute -top-4 -right-4 h-6 w-6 rounded-full bg-red-500 text-white opacity-0 group-hover:opacity-100 transition-opacity"
                          >
                            <Trash2 className="w-3 h-3" />
                          </Button>
                        </div>
                      );
                    })}
                    <Button
                      variant="outline"
                      onClick={addStat}
                      className="border-dashed border-2 border-white/20 text-white/40 hover:text-white hover:border-white/40 bg-transparent"
                    >
                      <Plus className="w-4 h-4 mr-2" /> Add Dado
                    </Button>
                  </div>
                </div>
              </div>

              <div className="absolute bottom-10 right-10 z-30">
                <div className="rounded-2xl border border-card-border bg-card/90 backdrop-blur-md p-4 shadow-card card-accent-top">
                  <p className="text-[10px] text-orange-500 font-black uppercase tracking-widest mb-2 text-center flex items-center justify-center gap-1">
                    <ImageIcon className="w-3 h-3" />
                    Imagem de fundo
                  </p>
                  <ImageUpload
                    value={state.hero.backgroundImageId || state.hero.backgroundImage || ""}
                    onChange={(url) =>
                      updateHero({ backgroundImageId: url, backgroundImage: undefined })
                    }
                    className="w-32 h-20"
                  />
                </div>
              </div>
            </div>
          </section>

          <section>
            <SectionLabel icon={Users}>Sobre o Unidade</SectionLabel>
            <div className="py-24 px-10 bg-card/40">
              <div className="container mx-auto grid grid-cols-1 lg:grid-cols-2 gap-16 items-center">
                <div className="relative">
                  <div className="relative aspect-4/5 overflow-hidden rounded-lg shadow-2xl">
                    <ImageUpload
                      value={state.about.image || ""}
                      onChange={(url) => updateAbout({ image: url })}
                      aspectRatio="portrait"
                      className="h-full w-full object-cover border-none rounded-none"
                    />
                  </div>
                  <div className="absolute -bottom-8 -right-4 lg:-right-8 bg-background border border-primary/40 p-6 rounded-lg shadow-glow z-20">
                    <EditableText
                      value={state.about.badgeYear || (foundedYear ? String(foundedYear) : "2013")}
                      onChange={(val) => updateAbout({ badgeYear: val })}
                      className="text-4xl font-bold text-orange-500 leading-none hover:outline hover:outline-orange-500/50 hover:outline-dashed transition-all rounded px-1 cursor-pointer"
                    />
                    <EditableText
                      value={state.about.badgeLabel || "FORJANDO ATLETAS"}
                      onChange={(val) => updateAbout({ badgeLabel: val })}
                      className="mt-2 text-[10px] uppercase tracking-widest text-muted-foreground font-bold hover:outline hover:outline-primary/50 hover:outline-dashed transition-all rounded px-1 cursor-pointer"
                    />
                    {foundedYear ? (
                      <p className="mt-2 text-[9px] text-muted-foreground max-w-[140px] leading-snug">
                        Preenchido pelo ano de abertura ({foundedYear}) em Configurações da
                        academia.
                      </p>
                    ) : null}
                  </div>
                </div>

                <div className="space-y-8">
                  <div>
                    <EditableText
                      value={state.about.subtitle || "SOBRE O Unidade"}
                      onChange={(val) => updateAbout({ subtitle: val })}
                      className="text-xs uppercase tracking-[0.3em] text-primary font-bold"
                    />
                    <EditableText
                      tagName="h2"
                      value={state.about.title}
                      onChange={(val) => updateAbout({ title: val })}
                      multiline
                      className="text-4xl lg:text-5xl font-bold text-foreground uppercase mt-3 leading-tight"
                    />
                    <EditableText
                      tagName="p"
                      value={state.about.description}
                      onChange={(val) => updateAbout({ description: val })}
                      multiline
                      className="mt-6 text-lg text-muted-foreground leading-relaxed"
                    />
                  </div>

                  <div className="grid sm:grid-cols-2 gap-4">
                    {(state.about.features || []).map((feature, i) => {
                      const IconComponent = iconMap[feature.icon || "Trophy"] || Trophy;
                      return (
                        <div
                          key={i}
                          className="group relative p-5 rounded-lg border border-border/60 bg-background/40 hover:border-primary/40 transition-all"
                        >
                          <div className="flex items-start gap-3">
                            <div className="shrink-0 mt-1">
                              <IconComponent className="w-6 h-6 text-primary" />
                            </div>
                            <div className="flex-1 min-w-0">
                              <EditableText
                                value={feature.title}
                                onChange={(val) => updateFeature(i, { title: val })}
                                className="font-bold text-foreground uppercase tracking-wider"
                              />
                              <EditableText
                                tagName="p"
                                value={feature.description}
                                onChange={(val) => updateFeature(i, { description: val })}
                                multiline
                                className="mt-2 text-sm text-muted-foreground leading-relaxed"
                              />
                            </div>
                          </div>
                          <div className="mt-3 flex items-center gap-2">
                            <span className="text-xs text-muted-foreground shrink-0">Ícone</span>
                            <Select
                              value={feature.icon || "Trophy"}
                              onValueChange={(val) => updateFeature(i, { icon: val })}
                            >
                              <SelectTrigger className="h-8 text-xs bg-card border-card-border flex-1">
                                <SelectValue />
                              </SelectTrigger>
                              <SelectContent>
                                {Object.keys(iconMap).map((iconName) => (
                                  <SelectItem key={iconName} value={iconName}>
                                    {iconName}
                                  </SelectItem>
                                ))}
                              </SelectContent>
                            </Select>
                          </div>
                          <Button
                            variant="ghost"
                            size="icon"
                            onClick={() => removeFeature(i)}
                            className="absolute -top-2 -right-2 h-6 w-6 rounded-full bg-red-500 text-white opacity-0 group-hover:opacity-100 transition-opacity shadow-lg"
                          >
                            <Trash2 className="w-3 h-3" />
                          </Button>
                        </div>
                      );
                    })}
                    <Button
                      variant="outline"
                      onClick={addFeature}
                      className="h-full min-h-[100px] border-dashed border-2 border-border/60 text-muted-foreground hover:text-primary hover:border-primary/40 hover:bg-primary/5 rounded-lg transition-all"
                    >
                      <Plus className="w-4 h-4 mr-2" /> Add Diferencial
                    </Button>
                  </div>
                </div>
              </div>
            </div>
          </section>
        </div>
      </div>
    </div>
  );
}
