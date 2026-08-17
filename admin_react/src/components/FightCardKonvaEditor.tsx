import {
  forwardRef,
  useCallback,
  useEffect,
  useImperativeHandle,
  useMemo,
  useRef,
  useState,
} from "react";
import type Konva from "konva";
import { Stage, Layer, Image as KonvaImage, Text, Rect } from "react-konva";
import { Transformer } from "react-konva";
import { FightCardKonvaFighterName } from "@/components/FightCardKonvaFighterName";
import { LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY } from "@/lib/fightCardLandscapeConfig";
import {
  defaultFooterElements,
  FightCardKonvaFooterBlock,
} from "@/components/FightCardKonvaFooter";
import {
  getCityTitleFontFamily,
  getFightTitleFontFamily,
  getSubtitleFontFamily,
  injectFightCardFontFaces,
  loadCityTitleFont,
  loadFightTitleFont,
  loadSubtitleFont,
  type CityTitleFontId,
  type FightTitleFontId,
  type SubtitleFontId,
} from "@/lib/fightCardTitleFonts";

function useImageWithCors(url?: string | null) {
  const src = url ?? "";
  const [img, setImg] = useState<HTMLImageElement | null>(null);
  useEffect(() => {
    let cancelled = false;
    if (!src) {
      setImg(null);
      return;
    }
    const i = new Image();
    i.crossOrigin = "anonymous";
    i.onload = () => {
      if (!cancelled) setImg(i);
    };
    i.onerror = () => {
      if (!cancelled) setImg(null);
    };
    i.src = src;
    return () => {
      cancelled = true;
    };
  }, [src]);
  return img;
}

export type FightCardKonvaElementType =
  | "photo"
  | "logo"
  | "text"
  | "footerDate"
  | "footerTime"
  | "footerLocation"
  | "sponsors"
  | "fighterName";

export type FightCardKonvaElement = {
  id: string;
  type: FightCardKonvaElementType;
  x: number;
  y: number;
  width: number;
  height: number;
  rotation?: number;
  zIndex: number;
  draggable?: boolean;
  /**
   * Para imagens adicionadas pelo usuário (dataURL ou URL).
   * Quando definido, a renderização usa esse source ao invés de photoA/photoB/logo.
   */
  srcUrl?: string;
  // text-specific
  text?: string;
  fill?: string;
  fontSize?: number;
  fontStyle?: string;
  fontFamily?: string;
  align?: "left" | "center" | "right";
  letterSpacing?: number;
};

export type FightCardKonvaEditorData = {
  width: number; // 1080
  height: number; // 1350
  backgroundUrl: string;
  /** Overlay PNG fixo no topo do canvas (ex.: moldura do card paisagem). */
  fixedTopOverlayUrl?: string | null;
  /** Overlay PNG fixo centralizado no canvas (ex.: tale of the tape paisagem). */
  fixedCenterOverlayUrl?: string | null;
  /** Overlay PNG fixo na base do canvas (ex.: painéis do rodapé paisagem). */
  fixedBottomOverlayUrl?: string | null;
  /** Desativa o escurecimento sobre o fundo (ex.: fundo.png já finalizado). */
  backgroundDimming?: boolean;
  /** Nome dos lutadores em uma linha (card paisagem). */
  fighterNameSingleLine?: boolean;
  /** Fonte fixa para title1/title2 (ex.: Tomorrow no card paisagem). */
  fixedTitleFontFamily?: string | null;
  fixedTitleFontStyle?: string | null;
  /** Fonte fixa do subtítulo (ex.: Norwester no card paisagem). */
  fixedSubtitleFontFamily?: string | null;
  /** Tamanhos fixos no canvas para title1 / title2 / subtitle (px). */
  fixedHeaderFontSizes?: {
    title1?: number;
    title2?: number;
    subtitle?: number;
    eventDate?: number;
    headerLocation?: number;
    headerAgeLabel?: number;
    headerAgeValue?: number;
    headerHeightLabel?: number;
    headerHeightValue?: number;
    headerWeightLabel?: number;
    headerWeightValue?: number;
    headerTeamLabel?: number;
    headerTeamValue?: number;
  };
  /** Texto da data no cabeçalho paisagem (ex.: Dia 28 de Setembro). */
  headerDateText?: string;
  /** Texto do local no cabeçalho paisagem (2 linhas, maiúsculas). */
  headerLocationText?: string;
  /** Idade lutador A (esquerda) no cabeçalho paisagem. */
  headerAgeLeftText?: string;
  /** Rótulo central da faixa de idade (ex.: IDADE). */
  headerAgeLabelText?: string;
  /** Idade lutador B (direita) no cabeçalho paisagem. */
  headerAgeRightText?: string;
  /** Altura lutador A (esquerda) no cabeçalho paisagem. */
  headerHeightLeftText?: string;
  /** Rótulo central da faixa de altura (ex.: ALTURA). */
  headerHeightLabelText?: string;
  /** Altura lutador B (direita) no cabeçalho paisagem. */
  headerHeightRightText?: string;
  /** Peso lutador A (esquerda) no cabeçalho paisagem. */
  headerWeightLeftText?: string;
  /** Rótulo central da faixa de peso (ex.: PESO). */
  headerWeightLabelText?: string;
  /** Peso lutador B (direita) no cabeçalho paisagem. */
  headerWeightRightText?: string;
  /** Equipe lutador A (esquerda) no cabeçalho paisagem. */
  headerTeamLeftText?: string;
  /** Rótulo central da faixa de equipe (ex.: EQUIPE). */
  headerTeamLabelText?: string;
  /** Equipe lutador B (direita) no cabeçalho paisagem. */
  headerTeamRightText?: string;
  photoAUrl?: string | null;
  photoBUrl?: string | null;
  logoUrl?: string | null;
  titleLine1: string;
  titleLine2?: string;
  subtitle?: string;
  titleAccentColor: string;
  /** Fonte da 1ª linha do título (ex.: ITAPIPOCA). */
  cityTitleFontId: CityTitleFontId;
  /** Fonte da 2ª linha do título (ex.: FIGHT). */
  fightTitleFontId: FightTitleFontId;
  /** Fonte do subtítulo (ex.: 2ª edição). */
  subtitleFontId: SubtitleFontId;
  nameA: string;
  nameB: string;
  /** Timestamp do evento (data + hora no rodapé). */
  eventDate: number;
  eventLocation?: string | null;
  sponsorLogoUrls?: string[];
  showSponsors?: boolean;
};

export type FightCardKonvaEditorRef = {
  exportPngBlob: (opts?: { pixelRatio?: number }) => Promise<Blob>;
};

type KonvaPointerEvent = Konva.KonvaEventObject<MouseEvent | TouchEvent>;

type Props = {
  data: FightCardKonvaEditorData;
  elements: FightCardKonvaElement[];
  selectedIds: string[];
  onSelectionChange: (ids: string[]) => void;
  onChangeElement: (id: string, patch: Partial<FightCardKonvaElement>) => void;
};

function safeUpper(s: string | undefined) {
  return (s ?? "").toUpperCase();
}

/** Ordem estável quando zIndex é igual (evita camadas “presas”). */
export function sortElementsByZIndex(elements: FightCardKonvaElement[]) {
  return [...elements].sort((a, b) => a.zIndex - b.zIndex || a.id.localeCompare(b.id));
}

function normalizeZIndex(elements: FightCardKonvaElement[], sorted: FightCardKonvaElement[]) {
  const zById = new Map(sorted.map((e, i) => [e.id, (i + 1) * 10]));
  return elements.map((e) => ({
    ...e,
    zIndex: zById.get(e.id) ?? e.zIndex,
  }));
}

/** Move o elemento uma posição acima na pilha visual. */
export function bringElementForward(
  elements: FightCardKonvaElement[],
  id: string,
): FightCardKonvaElement[] {
  const sorted = sortElementsByZIndex(elements);
  const pos = sorted.findIndex((e) => e.id === id);
  if (pos < 0 || pos >= sorted.length - 1) return elements;
  const next = [...sorted];
  [next[pos], next[pos + 1]] = [next[pos + 1], next[pos]];
  return normalizeZIndex(elements, next);
}

/** Move o elemento uma posição abaixo na pilha visual. */
export function sendElementBackward(
  elements: FightCardKonvaElement[],
  id: string,
): FightCardKonvaElement[] {
  const sorted = sortElementsByZIndex(elements);
  const pos = sorted.findIndex((e) => e.id === id);
  if (pos <= 0) return elements;
  const next = [...sorted];
  [next[pos], next[pos - 1]] = [next[pos - 1], next[pos]];
  return normalizeZIndex(elements, next);
}

/** Sobe vários elementos mantendo a ordem relativa entre eles. */
export function bringElementsForward(
  elements: FightCardKonvaElement[],
  ids: string[],
): FightCardKonvaElement[] {
  if (ids.length === 0) return elements;
  const sorted = sortElementsByZIndex(elements);
  const ordered = [...ids].sort(
    (a, b) => sorted.findIndex((e) => e.id === b) - sorted.findIndex((e) => e.id === a),
  );
  return ordered.reduce((acc, id) => bringElementForward(acc, id), elements);
}

/** Garante blocos de rodapé/patrocínios em layouts salvos antes dessa feature. */
export function mergeFooterElements(
  elements: FightCardKonvaElement[],
  opts?: { hasLocation?: boolean },
): FightCardKonvaElement[] {
  const defaults = defaultFooterElements(opts);
  const ids = new Set(elements.map((e) => e.id));
  const missing = defaults.filter((d) => !ids.has(d.id));
  if (!missing.length) return elements;
  const merged = [...elements, ...missing];
  return normalizeZIndex(merged, sortElementsByZIndex(merged));
}

/** Desce vários elementos mantendo a ordem relativa entre eles. */
export function sendElementsBackward(
  elements: FightCardKonvaElement[],
  ids: string[],
): FightCardKonvaElement[] {
  if (ids.length === 0) return elements;
  const sorted = sortElementsByZIndex(elements);
  const ordered = [...ids].sort(
    (a, b) => sorted.findIndex((e) => e.id === a) - sorted.findIndex((e) => e.id === b),
  );
  return ordered.reduce((acc, id) => sendElementBackward(acc, id), elements);
}

function isAdditiveSelect(evt: MouseEvent | TouchEvent) {
  if ("shiftKey" in evt) {
    return evt.shiftKey || evt.ctrlKey || evt.metaKey;
  }
  return false;
}

function applyTransformToElement(
  node: Konva.Node,
  el: FightCardKonvaElement,
): Partial<FightCardKonvaElement> {
  const scaleX = node.scaleX();
  const scaleY = node.scaleY();
  node.scaleX(1);
  node.scaleY(1);
  const patch: Partial<FightCardKonvaElement> = {
    x: node.x(),
    y: node.y(),
    width: Math.max(10, el.width * scaleX),
    height: Math.max(10, el.height * scaleY),
    rotation: node.rotation(),
  };
  if (el.type === "text" && el.fontSize) {
    patch.fontSize = Math.max(10, el.fontSize * scaleY);
  }
  return patch;
}

const FOOTER_TYPES = new Set<FightCardKonvaElementType>([
  "footerDate",
  "footerTime",
  "footerLocation",
  "sponsors",
]);

type KonvaImageElementProps = {
  el: FightCardKonvaElement;
  image: HTMLImageElement | null | undefined;
  isSelected: boolean;
  onSelect: (id: string, e: KonvaPointerEvent) => void;
  onChangeElement: (id: string, patch: Partial<FightCardKonvaElement>) => void;
  registerNode: (id: string, node: Konva.Node | null) => void;
  onImageReady: () => void;
};

function KonvaImageElement({
  el,
  image,
  isSelected,
  onSelect,
  onChangeElement,
  registerNode,
  onImageReady,
}: KonvaImageElementProps) {
  useEffect(() => {
    if (image) onImageReady();
  }, [image, onImageReady]);

  return (
    <KonvaImage
      name={el.id}
      id={el.id}
      image={image ?? undefined}
      x={el.x}
      y={el.y}
      width={el.width}
      height={el.height}
      rotation={el.rotation ?? 0}
      draggable={el.draggable ?? true}
      listening
      hitStrokeWidth={12}
      ref={(node) => registerNode(el.id, node)}
      onClick={(e) => {
        e.cancelBubble = true;
        onSelect(el.id, e);
      }}
      onTap={(e) => {
        e.cancelBubble = true;
        onSelect(el.id, e);
      }}
      onDragEnd={(ev) => {
        onChangeElement(el.id, { x: ev.target.x(), y: ev.target.y() });
      }}
      onTransformEnd={(ev) => {
        onChangeElement(el.id, applyTransformToElement(ev.target, el));
      }}
      stroke={isSelected ? "rgba(255,156,26,0.95)" : undefined}
      strokeWidth={isSelected ? 4 : 0}
    />
  );
}

type CustomImageElementProps = {
  el: FightCardKonvaElement;
  isSelected: boolean;
  onSelect: (id: string, e: KonvaPointerEvent) => void;
  onChangeElement: (id: string, patch: Partial<FightCardKonvaElement>) => void;
  registerNode: (id: string, node: Konva.Node | null) => void;
  onImageReady: () => void;
};

function CustomKonvaImageElement(props: CustomImageElementProps) {
  const img = useImageWithCors(props.el.srcUrl ?? null);
  return <KonvaImageElement {...props} image={img} />;
}

export const FightCardKonvaEditor = forwardRef<FightCardKonvaEditorRef, Props>(
  function FightCardKonvaEditor(
    { data, elements, selectedIds, onSelectionChange, onChangeElement },
    ref,
  ) {
    const stageRef = useRef<Konva.Stage | null>(null);
    const trRef = useRef<Konva.Transformer | null>(null);
    const nodeRefs = useRef<Record<string, Konva.Node>>({});
    const [transformerTick, setTransformerTick] = useState(0);
    const [fontReadyTick, setFontReadyTick] = useState(0);
    const selectedSet = useMemo(() => new Set(selectedIds), [selectedIds]);
    const cityTitleFontFamily = useMemo(
      () => getCityTitleFontFamily(data.cityTitleFontId),
      [data.cityTitleFontId],
    );
    const fightTitleFontFamily = useMemo(
      () => getFightTitleFontFamily(data.fightTitleFontId),
      [data.fightTitleFontId],
    );
    const subtitleFontFamily = useMemo(
      () => getSubtitleFontFamily(data.subtitleFontId),
      [data.subtitleFontId],
    );

    useEffect(() => {
      injectFightCardFontFaces();
      let cancelled = false;
      const loads: Promise<unknown>[] = [
        loadCityTitleFont(data.cityTitleFontId, 88),
        loadCityTitleFont("impact-italic", 56),
        loadFightTitleFont(data.fightTitleFontId, 88),
        loadSubtitleFont(data.subtitleFontId, 38),
      ];
      if (data.fixedTitleFontFamily && document?.fonts?.load) {
        const style = data.fixedTitleFontStyle ?? "bold italic";
        const title1Size = data.fixedHeaderFontSizes?.title1 ?? 39.3;
        const title2Size = data.fixedHeaderFontSizes?.title2 ?? 57;
        loads.push(
          document.fonts.load(`${style} ${title1Size}px Tomorrow`),
          document.fonts.load(`${style} ${title2Size}px Tomorrow`),
        );
      }
      if (data.fixedSubtitleFontFamily && document?.fonts?.load) {
        const subtitleSize = data.fixedHeaderFontSizes?.subtitle ?? 19.1;
        const eventDateSize = data.fixedHeaderFontSizes?.eventDate ?? 20;
        const headerLocationSize = data.fixedHeaderFontSizes?.headerLocation ?? 16.6;
        const headerAgeLabelSize = data.fixedHeaderFontSizes?.headerAgeLabel ?? 15.9;
        const headerAgeValueSize = data.fixedHeaderFontSizes?.headerAgeValue ?? 26.6;
        loads.push(document.fonts.load(`${subtitleSize}px Norwester`));
        loads.push(document.fonts.load(`${eventDateSize}px Norwester`));
        loads.push(document.fonts.load(`${headerLocationSize}px Norwester`));
        loads.push(document.fonts.load(`${headerAgeLabelSize}px Norwester`));
        loads.push(document.fonts.load(`${headerAgeValueSize}px Norwester`));
      }
      if ((data.fixedBottomOverlayUrl || data.fighterNameSingleLine) && document?.fonts?.load) {
        loads.push(
          document.fonts.load(`${LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY.fontSize}px Norwester`),
        );
      }
      void Promise.all(loads).then(() => {
        if (!cancelled) setFontReadyTick((t) => t + 1);
      });
      return () => {
        cancelled = true;
      };
    }, [
      data.cityTitleFontId,
      data.fightTitleFontId,
      data.subtitleFontId,
      data.fixedTitleFontFamily,
      data.fixedTitleFontStyle,
      data.fixedSubtitleFontFamily,
      data.fixedBottomOverlayUrl,
      data.fighterNameSingleLine,
      data.fixedHeaderFontSizes,
      data.headerDateText,
      data.headerLocationText,
      data.headerAgeLeftText,
      data.headerAgeLabelText,
      data.headerAgeRightText,
      data.headerHeightLeftText,
      data.headerHeightLabelText,
      data.headerHeightRightText,
      data.headerWeightLeftText,
      data.headerWeightLabelText,
      data.headerWeightRightText,
      data.headerTeamLeftText,
      data.headerTeamLabelText,
      data.headerTeamRightText,
      elements,
    ]);

    const bg = useImageWithCors(data.backgroundUrl);
    const topOverlay = useImageWithCors(data.fixedTopOverlayUrl);
    const centerOverlay = useImageWithCors(data.fixedCenterOverlayUrl);
    const bottomOverlay = useImageWithCors(data.fixedBottomOverlayUrl);
    const photoA = useImageWithCors(data.photoAUrl);
    const photoB = useImageWithCors(data.photoBUrl);
    const logo = useImageWithCors(data.logoUrl);

    const sorted = useMemo(() => sortElementsByZIndex(elements), [elements]);
    const namesAboveBottomOverlay = Boolean(data.fixedBottomOverlayUrl);
    const fighterNameSingleLine = Boolean(data.fighterNameSingleLine);
    const isFighterNameElement = useCallback(
      (el: FightCardKonvaElement) =>
        el.type === "fighterName" || el.id === "nameA" || el.id === "nameB",
      [],
    );
    const isBottomOverlayLabel = useCallback(
      (el: FightCardKonvaElement) => isFighterNameElement(el),
      [isFighterNameElement],
    );
    const bottomOverlayLabelElements = useMemo(
      () => sorted.filter(isBottomOverlayLabel),
      [isBottomOverlayLabel, sorted],
    );

    const registerNode = useCallback((id: string, node: Konva.Node | null) => {
      if (node) nodeRefs.current[id] = node;
      else delete nodeRefs.current[id];
    }, []);

    const refreshTransformer = useCallback(() => {
      setTransformerTick((t) => t + 1);
    }, []);

    const attachTransformer = useCallback(() => {
      const transformer = trRef.current;
      if (!transformer) return;
      const nodes = selectedIds
        .map((id) => nodeRefs.current[id])
        .filter((n): n is Konva.Node => Boolean(n));
      transformer.nodes(nodes);
      if (nodes.length > 0) transformer.forceUpdate();
      transformer.getLayer()?.batchDraw();
    }, [selectedIds]);

    const handleElementSelect = useCallback(
      (id: string, e: KonvaPointerEvent) => {
        if (isAdditiveSelect(e.evt)) {
          if (selectedSet.has(id)) {
            onSelectionChange(selectedIds.filter((x) => x !== id));
          } else {
            onSelectionChange([...selectedIds, id]);
          }
          return;
        }
        onSelectionChange([id]);
      },
      [onSelectionChange, selectedIds, selectedSet],
    );

    useEffect(() => {
      attachTransformer();
    }, [attachTransformer, elements, transformerTick, fontReadyTick]);

    useImperativeHandle(ref, () => ({
      exportPngBlob: async (opts) => {
        const stage = stageRef.current;
        if (!stage) throw new Error("Stage não inicializado.");
        const pixelRatio = opts?.pixelRatio ?? 1;
        const dataUrl = stage.toDataURL({ pixelRatio });
        const res = await fetch(dataUrl);
        return await res.blob();
      },
    }));

    const handleStageMouseDown = (e: KonvaPointerEvent) => {
      if (e.target === e.target.getStage()) onSelectionChange([]);
    };

    const title1 = safeUpper(data.titleLine1);
    const title2 = safeUpper(data.titleLine2);
    const sub = data.subtitle ? safeUpper(data.subtitle) : "";

    const getBuiltInImage = (id: string) => {
      if (id === "photoA") return photoA;
      if (id === "photoB") return photoB;
      if (id === "logo") return logo;
      return null;
    };

    return (
      <Stage
        width={data.width}
        height={data.height}
        ref={(node) => {
          stageRef.current = node;
        }}
        onMouseDown={handleStageMouseDown}
        onTouchStart={handleStageMouseDown}
      >
        <Layer listening={false}>
          {bg ? (
            <KonvaImage
              image={bg}
              x={0}
              y={0}
              width={data.width}
              height={data.height}
              listening={false}
            />
          ) : (
            <Rect
              x={0}
              y={0}
              width={data.width}
              height={data.height}
              fill="#0a0a0a"
              listening={false}
            />
          )}
          {data.backgroundDimming !== false ? (
            <Rect
              x={0}
              y={0}
              width={data.width}
              height={data.height}
              fill="rgba(0,0,0,0.28)"
              listening={false}
            />
          ) : null}
          {topOverlay ? (
            <KonvaImage
              image={topOverlay}
              x={0}
              y={0}
              width={data.width}
              height={data.height}
              listening={false}
            />
          ) : null}
        </Layer>

        <Layer>
          {sorted.map((el) => {
            if (el.type === "photo" || el.type === "logo") {
              const isSelected = selectedSet.has(el.id);
              if (el.srcUrl) {
                return (
                  <CustomKonvaImageElement
                    key={el.id}
                    el={el}
                    isSelected={isSelected}
                    onSelect={handleElementSelect}
                    onChangeElement={onChangeElement}
                    registerNode={registerNode}
                    onImageReady={refreshTransformer}
                  />
                );
              }
              return (
                <KonvaImageElement
                  key={el.id}
                  el={el}
                  image={getBuiltInImage(el.id)}
                  isSelected={isSelected}
                  onSelect={handleElementSelect}
                  onChangeElement={onChangeElement}
                  registerNode={registerNode}
                  onImageReady={refreshTransformer}
                />
              );
            }

            if (el.type === "fighterName" || el.id === "nameA" || el.id === "nameB") {
              if (namesAboveBottomOverlay) return null;
              const isSelected = selectedSet.has(el.id);
              const fullName = el.id === "nameB" ? data.nameB : data.nameA;
              return (
                <FightCardKonvaFighterName
                  key={`${el.id}-${fontReadyTick}`}
                  el={el}
                  fullName={fullName}
                  accentColor={data.titleAccentColor}
                  isSelected={isSelected}
                  singleLine={fighterNameSingleLine}
                  onSelect={handleElementSelect}
                  onChangeElement={onChangeElement}
                  registerNode={registerNode}
                  onTransformEnd={(node, target) => {
                    onChangeElement(target.id, applyTransformToElement(node, target));
                  }}
                />
              );
            }

            if (FOOTER_TYPES.has(el.type)) {
              const isSelected = selectedSet.has(el.id);
              return (
                <FightCardKonvaFooterBlock
                  key={el.id}
                  el={el}
                  isSelected={isSelected}
                  eventDate={data.eventDate}
                  eventLocation={data.eventLocation}
                  sponsorLogoUrls={data.sponsorLogoUrls ?? []}
                  showSponsors={data.showSponsors ?? false}
                  showFooterDate={true}
                  showFooterTime={true}
                  showFooterLocation={true}
                  onSelect={handleElementSelect}
                  onChangeElement={onChangeElement}
                  registerNode={registerNode}
                  onTransformEnd={(node, target) => {
                    onChangeElement(target.id, applyTransformToElement(node, target));
                  }}
                />
              );
            }

            if (el.type === "text") {
              if (el.id === "vs") return null;
              const isSelected = selectedSet.has(el.id);
              let text = el.text ?? "";
              if (el.id === "title1") text = title1;
              if (el.id === "title2") text = title2;
              if (el.id === "subtitle") text = sub;
              if (el.id === "headerDate") text = data.headerDateText ?? "";
              if (el.id === "headerLocation") text = data.headerLocationText ?? "";
              if (el.id === "headerAgeA") text = data.headerAgeLeftText ?? "";
              if (el.id === "headerAgeLabel") text = data.headerAgeLabelText ?? "IDADE";
              if (el.id === "headerAgeB") text = data.headerAgeRightText ?? "";
              if (el.id === "headerHeightA") text = data.headerHeightLeftText ?? "";
              if (el.id === "headerHeightLabel") text = data.headerHeightLabelText ?? "ALTURA";
              if (el.id === "headerHeightB") text = data.headerHeightRightText ?? "";
              if (el.id === "headerWeightA") text = data.headerWeightLeftText ?? "";
              if (el.id === "headerWeightLabel") text = data.headerWeightLabelText ?? "PESO";
              if (el.id === "headerWeightB") text = data.headerWeightRightText ?? "";
              if (el.id === "headerTeamA") text = data.headerTeamLeftText ?? "";
              if (el.id === "headerTeamLabel") text = data.headerTeamLabelText ?? "EQUIPE";
              if (el.id === "headerTeamB") text = data.headerTeamRightText ?? "";
              if (el.id === "vs") text = "VS";

              const isHeaderStatValue =
                el.id === "headerAgeA" ||
                el.id === "headerAgeB" ||
                el.id === "headerHeightA" ||
                el.id === "headerHeightB" ||
                el.id === "headerWeightA" ||
                el.id === "headerWeightB" ||
                el.id === "headerTeamA" ||
                el.id === "headerTeamB";
              const isHeaderStatLabel =
                el.id === "headerAgeLabel" ||
                el.id === "headerHeightLabel" ||
                el.id === "headerWeightLabel" ||
                el.id === "headerTeamLabel";

              const fill =
                el.id === "title1" || el.id === "headerLocation" || isHeaderStatValue
                  ? (el.fill ?? "#ffffff")
                  : el.id === "title2"
                    ? (el.fill ?? data.titleAccentColor)
                    : el.id === "subtitle" || el.id === "headerDate" || isHeaderStatLabel
                      ? (el.fill ?? "#c89a3a")
                      : (el.fill ?? "#ffffff");

              const isCityLine = el.id === "title1";
              const isFightLine = el.id === "title2";
              const isSubtitleLine =
                el.id === "subtitle" ||
                el.id === "headerDate" ||
                el.id === "headerLocation" ||
                el.id === "headerAgeA" ||
                el.id === "headerAgeLabel" ||
                el.id === "headerAgeB" ||
                el.id === "headerHeightA" ||
                el.id === "headerHeightLabel" ||
                el.id === "headerHeightB" ||
                el.id === "headerWeightA" ||
                el.id === "headerWeightLabel" ||
                el.id === "headerWeightB" ||
                el.id === "headerTeamA" ||
                el.id === "headerTeamLabel" ||
                el.id === "headerTeamB";
              const useFixedTitleFont = Boolean(data.fixedTitleFontFamily);
              const useFixedSubtitleFont = Boolean(data.fixedSubtitleFontFamily);
              const fontFamily =
                isCityLine || isFightLine
                  ? useFixedTitleFont
                    ? (data.fixedTitleFontFamily as string)
                    : isCityLine
                      ? cityTitleFontFamily
                      : fightTitleFontFamily
                  : isSubtitleLine
                    ? useFixedSubtitleFont
                      ? (data.fixedSubtitleFontFamily as string)
                      : subtitleFontFamily
                    : (el.fontFamily ?? "system-ui, -apple-system, Segoe UI, sans-serif");
              const fontStyle =
                isCityLine || isFightLine
                  ? useFixedTitleFont
                    ? (el.fontStyle ?? data.fixedTitleFontStyle ?? "bold italic")
                    : "normal"
                  : isSubtitleLine
                    ? useFixedSubtitleFont
                      ? (el.fontStyle ?? "normal")
                      : "normal"
                    : (el.fontStyle ?? "900");

              const isHeaderLine =
                el.id === "title1" ||
                el.id === "title2" ||
                el.id === "subtitle" ||
                el.id === "headerDate" ||
                el.id === "headerLocation" ||
                el.id === "headerAgeA" ||
                el.id === "headerAgeLabel" ||
                el.id === "headerAgeB" ||
                el.id === "headerHeightA" ||
                el.id === "headerHeightLabel" ||
                el.id === "headerHeightB" ||
                el.id === "headerWeightA" ||
                el.id === "headerWeightLabel" ||
                el.id === "headerWeightB" ||
                el.id === "headerTeamA" ||
                el.id === "headerTeamLabel" ||
                el.id === "headerTeamB";
              const isLocked = el.draggable === false;
              const canvasFontSize =
                el.id === "title1" && data.fixedHeaderFontSizes?.title1 != null
                  ? data.fixedHeaderFontSizes.title1
                  : el.id === "title2" && data.fixedHeaderFontSizes?.title2 != null
                    ? data.fixedHeaderFontSizes.title2
                    : el.id === "subtitle" && data.fixedHeaderFontSizes?.subtitle != null
                      ? data.fixedHeaderFontSizes.subtitle
                      : el.id === "headerDate" && data.fixedHeaderFontSizes?.eventDate != null
                        ? data.fixedHeaderFontSizes.eventDate
                        : el.id === "headerLocation" &&
                            data.fixedHeaderFontSizes?.headerLocation != null
                          ? data.fixedHeaderFontSizes.headerLocation
                          : el.id === "headerAgeLabel" &&
                              data.fixedHeaderFontSizes?.headerAgeLabel != null
                            ? data.fixedHeaderFontSizes.headerAgeLabel
                            : el.id === "headerHeightLabel" &&
                                data.fixedHeaderFontSizes?.headerHeightLabel != null
                              ? data.fixedHeaderFontSizes.headerHeightLabel
                              : el.id === "headerWeightLabel" &&
                                  data.fixedHeaderFontSizes?.headerWeightLabel != null
                                ? data.fixedHeaderFontSizes.headerWeightLabel
                                : el.id === "headerTeamLabel" &&
                                    data.fixedHeaderFontSizes?.headerTeamLabel != null
                                  ? data.fixedHeaderFontSizes.headerTeamLabel
                                  : (el.id === "headerAgeA" || el.id === "headerAgeB") &&
                                      data.fixedHeaderFontSizes?.headerAgeValue != null
                                    ? data.fixedHeaderFontSizes.headerAgeValue
                                    : (el.id === "headerHeightA" || el.id === "headerHeightB") &&
                                        data.fixedHeaderFontSizes?.headerHeightValue != null
                                      ? data.fixedHeaderFontSizes.headerHeightValue
                                      : (el.id === "headerWeightA" || el.id === "headerWeightB") &&
                                          data.fixedHeaderFontSizes?.headerWeightValue != null
                                        ? data.fixedHeaderFontSizes.headerWeightValue
                                        : (el.id === "headerTeamA" || el.id === "headerTeamB") &&
                                            data.fixedHeaderFontSizes?.headerTeamValue != null
                                          ? data.fixedHeaderFontSizes.headerTeamValue
                                          : (el.fontSize ?? 48);
              const canvasLineHeight =
                el.id === "headerLocation" ? 1.25 : isHeaderLine ? 1 : undefined;

              return (
                <Text
                  key={`${el.id}-${fontReadyTick}`}
                  name={el.id}
                  id={el.id}
                  x={el.x}
                  y={el.y}
                  width={el.width}
                  height={el.height}
                  text={text}
                  fill={fill}
                  fontSize={canvasFontSize}
                  fontStyle={fontStyle}
                  fontFamily={fontFamily}
                  align={el.align ?? "center"}
                  verticalAlign={isHeaderLine ? "middle" : undefined}
                  lineHeight={canvasLineHeight}
                  letterSpacing={el.letterSpacing}
                  wrap="none"
                  draggable={!isLocked}
                  listening={!isLocked}
                  ref={(node) => {
                    if (isLocked) {
                      delete nodeRefs.current[el.id];
                      return;
                    }
                    registerNode(el.id, node);
                  }}
                  onClick={
                    isLocked
                      ? undefined
                      : (e) => {
                          e.cancelBubble = true;
                          handleElementSelect(el.id, e);
                        }
                  }
                  onTap={
                    isLocked
                      ? undefined
                      : (e) => {
                          e.cancelBubble = true;
                          handleElementSelect(el.id, e);
                        }
                  }
                  onDragEnd={
                    isLocked
                      ? undefined
                      : (ev) => {
                          onChangeElement(el.id, { x: ev.target.x(), y: ev.target.y() });
                        }
                  }
                  onTransformEnd={
                    isLocked
                      ? undefined
                      : (ev) => {
                          onChangeElement(el.id, applyTransformToElement(ev.target, el));
                        }
                  }
                  stroke={isSelected && !isLocked ? "rgba(255,156,26,0.95)" : undefined}
                  strokeWidth={isSelected && !isLocked ? 2 : 0}
                />
              );
            }

            return null;
          })}
        </Layer>

        {centerOverlay ? (
          <Layer listening={false}>
            <KonvaImage
              image={centerOverlay}
              x={0}
              y={0}
              width={data.width}
              height={data.height}
              listening={false}
            />
          </Layer>
        ) : null}

        {bottomOverlay ? (
          <Layer listening={false}>
            <KonvaImage
              image={bottomOverlay}
              x={0}
              y={0}
              width={data.width}
              height={data.height}
              listening={false}
            />
          </Layer>
        ) : null}

        {namesAboveBottomOverlay ? (
          <Layer>
            {bottomOverlayLabelElements.map((el) => {
              const isSelected = selectedSet.has(el.id);
              const fullName = el.id === "nameB" ? data.nameB : data.nameA;
              return (
                <FightCardKonvaFighterName
                  key={`${el.id}-${fontReadyTick}`}
                  el={el}
                  fullName={fullName}
                  accentColor={data.titleAccentColor}
                  isSelected={isSelected}
                  singleLine={fighterNameSingleLine}
                  onSelect={handleElementSelect}
                  onChangeElement={onChangeElement}
                  registerNode={registerNode}
                  onTransformEnd={(node, target) => {
                    onChangeElement(target.id, applyTransformToElement(node, target));
                  }}
                />
              );
            })}
          </Layer>
        ) : null}

        <Layer>
          <Transformer
            ref={(node) => {
              trRef.current = node;
            }}
            rotateEnabled={false}
            keepRatio={false}
            resizeEnabled
            borderStroke="rgba(255,156,26,0.9)"
            anchorStroke="rgba(255,156,26,0.9)"
            anchorFill="rgba(0,0,0,0.85)"
            anchorSize={14}
            anchorCornerRadius={2}
            padding={4}
            boundBoxFunc={(oldBox, newBox) => {
              if (newBox.width < 10 || newBox.height < 10) return oldBox;
              return newBox;
            }}
          />
        </Layer>
      </Stage>
    );
  },
);
