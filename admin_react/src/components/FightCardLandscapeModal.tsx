import { useEffect, useMemo, useRef, useState } from "react";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import {
  DEFAULT_CITY_TITLE_FONT_ID,
  DEFAULT_FIGHT_TITLE_FONT_ID,
  DEFAULT_SUBTITLE_FONT_ID,
} from "@/lib/fightCardTitleFonts";
import {
  FIGHT_CARD_LANDSCAPE,
  LANDSCAPE_CANVAS_FONT_SIZES,
  LANDSCAPE_FIGHTER_LAYOUT,
  LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY,
  LANDSCAPE_FIXED_HEADER_IDS,
  LANDSCAPE_SUBTITLE_TYPOGRAPHY,
  LANDSCAPE_TITLE_TYPOGRAPHY,
  applyLandscapeTitleTypography,
  alignLandscapeFighterNames,
  ensureLandscapeFighterPhotos,
  formatLandscapeHeaderDate,
  formatLandscapeHeaderHeight,
  formatLandscapeHeaderLocation,
  formatLandscapeHeaderTeam,
  formatLandscapeHeaderWeight,
  computeLandscapePreviewLayout,
  sanitizeLandscapeElements,
  getLandscapeBackgroundUrl,
  getLandscapeDefaultElements,
  preloadLandscapeTitleFonts,
} from "@/lib/fightCardLandscapeConfig";
import { useToast } from "@/hooks/use-toast";
import { Download, Share2, Loader2, Save } from "lucide-react";
import {
  FightCardKonvaEditor,
  mergeFooterElements,
  sortElementsByZIndex,
  type FightCardKonvaEditorRef,
  type FightCardKonvaElement,
} from "@/components/FightCardKonvaEditor";
import type {
  CompetitorInput,
  FightCardCT,
  FightCardEvent,
  FightCardRegistration,
  FightCardSponsor,
} from "@/lib/fightCardTypes";

interface FightCardLandscapeModalProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  registrationA: FightCardRegistration | null;
  registrationB: FightCardRegistration | null;
  event: FightCardEvent;
  unidade: FightCardCT;
  sponsors?: FightCardSponsor[];
}

function calculateAge(birthDate: string | null | undefined): number | undefined {
  if (!birthDate) return undefined;
  const birth = new Date(birthDate);
  if (Number.isNaN(birth.getTime())) return undefined;
  const today = new Date();
  let age = today.getFullYear() - birth.getFullYear();
  const m = today.getMonth() - birth.getMonth();
  if (m < 0 || (m === 0 && today.getDate() < birth.getDate())) age -= 1;
  return age >= 0 ? age : undefined;
}

function toCompetitor(reg: FightCardRegistration): CompetitorInput {
  const name = reg.student?.name ?? reg.guestName ?? "Participante";
  const birthDate = reg.birthDate ?? reg.student?.birthDate ?? undefined;
  return {
    name,
    photoUrl: reg.photoUrl ?? null,
    weightKg: reg.competitionWeightKg ?? undefined,
    division: reg.competitionDivision ?? undefined,
    team: reg.team ?? undefined,
    city: reg.city ?? undefined,
    ageYears: calculateAge(birthDate),
    heightCm: reg.competitionHeightCm ?? undefined,
    belt: reg.belt ?? undefined,
  };
}

function splitTitleLines(title: string): { t1: string; t2?: string } {
  const normalized = (title ?? "").trim().replace(/\s+/g, " ");
  if (!normalized) return { t1: "" };
  if (normalized.includes("\n")) {
    const [a, b] = normalized.split("\n").map((s) => s.trim());
    return { t1: a ?? "", t2: b || undefined };
  }
  if (normalized.includes("|")) {
    const [a, b] = normalized.split("|").map((s) => s.trim());
    return { t1: a ?? "", t2: b || undefined };
  }
  const parts = normalized.split(" ");
  if (parts.length <= 1) return { t1: normalized };
  return { t1: parts[0] ?? normalized, t2: parts.slice(1).join(" ") || undefined };
}

function normalizeElementZIndex(elements: FightCardKonvaElement[]) {
  return sortElementsByZIndex(elements).map((e, i) => ({
    ...e,
    zIndex: (i + 1) * 10,
  }));
}

function normalizeFighterNameElements(elements: FightCardKonvaElement[]) {
  return elements.map((e) => {
    if (e.id !== "nameA" && e.id !== "nameB") return e;
    return {
      ...e,
      type: "fighterName" as const,
      height: LANDSCAPE_FIGHTER_LAYOUT.nameHeight,
      width: LANDSCAPE_FIGHTER_LAYOUT.nameWidth,
      fontSize: LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY.fontSize,
      fontFamily: LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY.fontFamily,
      fontStyle: LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY.fontStyle,
      fill: LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY.fill,
      align: "center" as const,
      draggable: false,
    };
  });
}

function processLandscapeElements(
  elements: FightCardKonvaElement[],
  hasLocation: boolean,
): FightCardKonvaElement[] {
  return sanitizeLandscapeElements(
    alignLandscapeFighterNames(
      applyLandscapeTitleTypography(
        normalizeFighterNameElements(
          ensureLandscapeFighterPhotos(mergeFooterElements(elements, { hasLocation })),
        ),
      ),
    ),
  );
}

export function FightCardLandscapeModal({
  open,
  onOpenChange,
  registrationA,
  registrationB,
  event,
  unidade,
  sponsors,
}: FightCardLandscapeModalProps) {
  const { toast } = useToast();
  const editorRef = useRef<FightCardKonvaEditorRef>(null);
  const previewContainerRef = useRef<HTMLDivElement>(null);
  const [rendering, setRendering] = useState(false);
  const [blob, setBlob] = useState<Blob | null>(null);
  const [selectedIds, setSelectedIds] = useState<string[]>([]);
  const [elements, setElements] = useState<FightCardKonvaElement[]>(() =>
    getLandscapeDefaultElements(event.location),
  );

  const assetBaseUrl = (import.meta as { env?: { BASE_URL?: string } })?.env?.BASE_URL ?? "/";

  const backgroundUrl = useMemo(() => getLandscapeBackgroundUrl(assetBaseUrl), [assetBaseUrl]);

  const [previewWidth, setPreviewWidth] = useState<number>(FIGHT_CARD_LANDSCAPE.canvasWidth);

  useEffect(() => {
    if (!open) return;
    const el = previewContainerRef.current;
    if (!el) return;

    const updatePreviewWidth = () => {
      const styles = getComputedStyle(el);
      const horizontalPadding = parseFloat(styles.paddingLeft) + parseFloat(styles.paddingRight);
      const next = el.clientWidth - horizontalPadding;
      if (next <= 0) return;
      setPreviewWidth(next);
    };

    updatePreviewWidth();
    const observer = new ResizeObserver(updatePreviewWidth);
    observer.observe(el);
    return () => observer.disconnect();
  }, [open]);

  const { canvasWidth, canvasHeight, previewW, previewH, scale } = useMemo(
    () => computeLandscapePreviewLayout(previewWidth),
    [previewWidth],
  );

  const settingsStorageKey = useMemo(() => {
    const ctKey = (unidade?.name ?? "unidade").trim().toLowerCase().replace(/\s+/g, "-");
    const evKey = `${event.title}__${event.startsAt}`.trim().toLowerCase().replace(/\s+/g, "-");
    return `fitflow:fightcardLandscapeSettings:${ctKey}:${evKey}`;
  }, [unidade?.name, event.title, event.startsAt]);

  useEffect(() => {
    if (!open) return;
    void preloadLandscapeTitleFonts();
  }, [open]);

  useEffect(() => {
    if (!open) return;
    setSelectedIds((prev) =>
      prev.filter((id) => !(LANDSCAPE_FIXED_HEADER_IDS as readonly string[]).includes(id)),
    );
    setElements((prev) => processLandscapeElements(prev, Boolean((event.location ?? "").trim())));
  }, [open, event.location]);

  const sponsorLogoUrls = useMemo(
    () => (sponsors ?? []).map((s) => s.url).filter((u): u is string => Boolean(u)),
    [sponsors],
  );
  const hasSponsors = sponsorLogoUrls.length > 0;
  const [showSponsors, setShowSponsors] = useState(hasSponsors);
  useEffect(() => {
    setShowSponsors(hasSponsors);
  }, [hasSponsors]);

  useEffect(() => {
    if (!open) return;
    try {
      const raw = localStorage.getItem(settingsStorageKey);
      if (!raw) return;
      const parsed = JSON.parse(raw) as {
        showSponsors?: boolean;
        elements?: FightCardKonvaElement[];
      };
      if (typeof parsed.showSponsors === "boolean") setShowSponsors(parsed.showSponsors);
      if (Array.isArray(parsed.elements) && parsed.elements.length) {
        setElements(
          processLandscapeElements(
            normalizeElementZIndex(parsed.elements),
            Boolean((event.location ?? "").trim()),
          ),
        );
      }
    } catch {
      // ignora dados inválidos
    }
  }, [open, settingsStorageKey, event.location]);

  const a = useMemo(() => (registrationA ? toCompetitor(registrationA) : null), [registrationA]);
  const b = useMemo(() => (registrationB ? toCompetitor(registrationB) : null), [registrationB]);

  const sponsorsKey = useMemo(() => sponsorLogoUrls.join("|"), [sponsorLogoUrls]);

  const resolvedTopTitle = useMemo(() => event.title.trim() || "Evento", [event.title]);

  const resolvedSubtitle = useMemo(() => {
    const s = (event.cardEdition ?? "").trim();
    return s || undefined;
  }, [event.cardEdition]);

  const headerDateText = useMemo(() => formatLandscapeHeaderDate(event.startsAt), [event.startsAt]);

  const headerLocationText = useMemo(
    () => formatLandscapeHeaderLocation(event.location),
    [event.location],
  );

  const headerAgeLeftText = useMemo(
    () => (a?.ageYears != null ? String(a.ageYears) : ""),
    [a?.ageYears],
  );

  const headerAgeRightText = useMemo(
    () => (b?.ageYears != null ? String(b.ageYears) : ""),
    [b?.ageYears],
  );

  const headerHeightLeftText = useMemo(
    () => formatLandscapeHeaderHeight(a?.heightCm),
    [a?.heightCm],
  );

  const headerHeightRightText = useMemo(
    () => formatLandscapeHeaderHeight(b?.heightCm),
    [b?.heightCm],
  );

  const headerWeightLeftText = useMemo(
    () => formatLandscapeHeaderWeight(a?.weightKg),
    [a?.weightKg],
  );

  const headerWeightRightText = useMemo(
    () => formatLandscapeHeaderWeight(b?.weightKg),
    [b?.weightKg],
  );

  const headerTeamLeftText = useMemo(() => formatLandscapeHeaderTeam(a?.team), [a?.team]);

  const headerTeamRightText = useMemo(() => formatLandscapeHeaderTeam(b?.team), [b?.team]);

  const handleSaveSettings = () => {
    try {
      localStorage.setItem(
        settingsStorageKey,
        JSON.stringify({
          showSponsors,
          elements,
        }),
      );
      toast({
        title: "Configurações salvas",
        description: "Esse template paisagem vai abrir com essas opções para esse evento.",
      });
    } catch (err) {
      toast({
        variant: "destructive",
        title: "Não foi possível salvar",
        description: (err as { message?: string })?.message ?? "Erro desconhecido.",
      });
    }
  };

  useEffect(() => {
    if (!open || !a || !b) return;
    let cancelled = false;
    setRendering(true);
    setBlob(null);
    Promise.resolve()
      .then(async () => {
        const ref = editorRef.current;
        if (!ref) throw new Error("Editor não inicializado.");
        return await ref.exportPngBlob({ pixelRatio: 1 });
      })
      .then((exported) => {
        if (!cancelled) setBlob(exported);
      })
      .catch((err) => {
        console.error("[FightCardLandscapeModal] export error", err);
        if (!cancelled) {
          toast({
            variant: "destructive",
            title: "Erro ao gerar card",
            description: (err as { message?: string })?.message ?? String(err),
          });
        }
      })
      .finally(() => {
        if (!cancelled) setRendering(false);
      });
    return () => {
      cancelled = true;
    };
  }, [
    open,
    a,
    b,
    resolvedTopTitle,
    resolvedSubtitle,
    headerDateText,
    headerLocationText,
    headerAgeLeftText,
    headerAgeRightText,
    headerHeightLeftText,
    headerHeightRightText,
    headerWeightLeftText,
    headerWeightRightText,
    headerTeamLeftText,
    headerTeamRightText,
    elements,
    showSponsors,
    sponsorsKey,
    toast,
  ]);

  const filename = useMemo(() => {
    const safe = (s: string) =>
      s
        .replace(/[^\p{L}\p{N}]+/gu, "-")
        .replace(/^-+|-+$/g, "")
        .slice(0, 40);
    const aName = a ? safe(a.name) : "lutador-a";
    const bName = b ? safe(b.name) : "lutador-b";
    return `card-paisagem-${aName}-vs-${bName}.png`;
  }, [a, b]);

  const handleDownload = () => {
    if (!blob) return;
    const url = URL.createObjectURL(blob);
    const link = document.createElement("a");
    link.href = url;
    link.download = filename;
    document.body.appendChild(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  };

  const handleShare = async () => {
    if (!blob) return;
    const file = new File([blob], filename, { type: "image/png" });
    const navAny = navigator as Navigator & {
      canShare?: (data: ShareData) => boolean;
    };
    if (navAny.canShare && navAny.canShare({ files: [file] }) && navigator.share) {
      try {
        await navigator.share({
          files: [file],
          title: event.title,
          text: `${a?.name ?? ""} vs ${b?.name ?? ""}`,
        });
        return;
      } catch (err: unknown) {
        const e = err as { name?: string };
        if (e?.name === "AbortError") return;
      }
    }
    handleDownload();
    const text = encodeURIComponent(`${event.title}\n${a?.name ?? ""} vs ${b?.name ?? ""}`);
    window.open(`https://wa.me/?text=${text}`, "_blank");
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="w-[min(98vw,1360px)] max-w-none max-h-[92vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle>Card de duelo (paisagem)</DialogTitle>
          <DialogDescription>
            {a?.name ?? "Lutador A"} vs {b?.name ?? "Lutador B"}
          </DialogDescription>
        </DialogHeader>

        <div className="space-y-4 py-2">
          <div className="space-y-3">
            <div className="grid grid-cols-1 gap-3 rounded-lg border border-card-border bg-muted/20 px-3 py-2">
              <div className="space-y-1.5">
                <Label className="text-sm font-semibold">Título do topo</Label>
                <p className="rounded-md border border-card-border bg-card/60 px-3 py-2 text-sm font-semibold text-foreground">
                  {resolvedTopTitle}
                </p>
                <p className="text-[11px] text-muted-foreground">
                  Usa automaticamente o título do evento. Para alterar, use{" "}
                  <span className="text-foreground">Editar evento</span>.
                </p>
                <p className="text-[11px] text-muted-foreground">
                  Edição do card (ex.: 2ª edição): edite em{" "}
                  <span className="text-foreground">Editar evento</span>.
                  {resolvedSubtitle ? (
                    <>
                      {" "}
                      Atual: <span className="text-orange-300">{resolvedSubtitle}</span>
                    </>
                  ) : (
                    <> Nenhuma edição cadastrada.</>
                  )}
                </p>
              </div>
            </div>
          </div>

          <div
            ref={previewContainerRef}
            className="relative w-full min-w-0 rounded-xl border border-card-border bg-muted/20 p-2"
          >
            {a && b ? (
              <div
                className="mx-auto overflow-hidden rounded-lg"
                style={{ width: previewW, height: previewH }}
              >
                <div
                  className="origin-top-left"
                  style={{
                    transform: `scale(${scale})`,
                    width: canvasWidth,
                    height: canvasHeight,
                  }}
                >
                  <FightCardKonvaEditor
                    ref={editorRef}
                    data={{
                      width: canvasWidth,
                      height: canvasHeight,
                      backgroundUrl,
                      backgroundDimming: false,
                      fighterNameSingleLine: true,
                      photoAUrl: a.photoUrl ?? null,
                      photoBUrl: b.photoUrl ?? null,
                      logoUrl: null,
                      titleLine1: splitTitleLines(resolvedTopTitle).t1,
                      titleLine2: splitTitleLines(resolvedTopTitle).t2,
                      subtitle: resolvedSubtitle,
                      titleAccentColor: LANDSCAPE_TITLE_TYPOGRAPHY.fightLine.fill,
                      fixedTitleFontFamily: LANDSCAPE_TITLE_TYPOGRAPHY.fontFamily,
                      fixedTitleFontStyle: LANDSCAPE_TITLE_TYPOGRAPHY.fontStyle,
                      fixedSubtitleFontFamily: LANDSCAPE_SUBTITLE_TYPOGRAPHY.fontFamily,
                      fixedHeaderFontSizes: {
                        title1: LANDSCAPE_CANVAS_FONT_SIZES.title1,
                        title2: LANDSCAPE_CANVAS_FONT_SIZES.title2,
                        subtitle: LANDSCAPE_CANVAS_FONT_SIZES.subtitle,
                        eventDate: LANDSCAPE_CANVAS_FONT_SIZES.eventDate,
                        headerLocation: LANDSCAPE_CANVAS_FONT_SIZES.headerLocation,
                        headerAgeLabel: LANDSCAPE_CANVAS_FONT_SIZES.headerAgeLabel,
                        headerAgeValue: LANDSCAPE_CANVAS_FONT_SIZES.headerAgeValue,
                        headerHeightLabel: LANDSCAPE_CANVAS_FONT_SIZES.headerHeightLabel,
                        headerHeightValue: LANDSCAPE_CANVAS_FONT_SIZES.headerHeightValue,
                        headerWeightLabel: LANDSCAPE_CANVAS_FONT_SIZES.headerWeightLabel,
                        headerWeightValue: LANDSCAPE_CANVAS_FONT_SIZES.headerWeightValue,
                        headerTeamLabel: LANDSCAPE_CANVAS_FONT_SIZES.headerTeamLabel,
                        headerTeamValue: LANDSCAPE_CANVAS_FONT_SIZES.headerTeamValue,
                      },
                      headerDateText,
                      headerLocationText,
                      headerAgeLeftText,
                      headerAgeLabelText: "IDADE",
                      headerAgeRightText,
                      headerHeightLeftText,
                      headerHeightLabelText: "ALTURA",
                      headerHeightRightText,
                      headerWeightLeftText,
                      headerWeightLabelText: "PESO",
                      headerWeightRightText,
                      headerTeamLeftText,
                      headerTeamLabelText: "EQUIPE",
                      headerTeamRightText,
                      cityTitleFontId: DEFAULT_CITY_TITLE_FONT_ID,
                      fightTitleFontId: DEFAULT_FIGHT_TITLE_FONT_ID,
                      subtitleFontId: DEFAULT_SUBTITLE_FONT_ID,
                      nameA: a.name,
                      nameB: b.name,
                      eventDate: event.startsAt,
                      eventLocation: event.location,
                      sponsorLogoUrls: [],
                      showSponsors: false,
                    }}
                    elements={elements}
                    selectedIds={selectedIds}
                    onSelectionChange={setSelectedIds}
                    onChangeElement={(id, patch) => {
                      setElements((prev) =>
                        prev.map((e) => (e.id === id ? { ...e, ...patch } : e)),
                      );
                    }}
                  />
                </div>
              </div>
            ) : null}
            {rendering && (
              <div className="absolute inset-0 bg-black/40 backdrop-blur-sm flex items-center justify-center">
                <Loader2 className="w-6 h-6 animate-spin text-orange-300" />
              </div>
            )}
            {(!a || !b) && (
              <div className="absolute inset-0 bg-card/80 flex items-center justify-center p-6 text-center text-sm text-muted-foreground">
                Selecione dois inscritos para gerar o card.
              </div>
            )}
          </div>
        </div>

        <DialogFooter className="gap-2">
          <Button variant="outline" onClick={handleSaveSettings}>
            <Save className="w-4 h-4 mr-1.5" />
            Salvar
          </Button>
          <Button variant="outline" onClick={handleShare} disabled={!blob || rendering}>
            <Share2 className="w-4 h-4 mr-1.5" />
            Compartilhar
          </Button>
          <Button onClick={handleDownload} disabled={!blob || rendering}>
            <Download className="w-4 h-4 mr-1.5" />
            Baixar PNG
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
