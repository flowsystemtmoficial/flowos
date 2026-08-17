import { useEffect, useMemo, useState, type ReactNode } from "react";
import { Group, Image as KonvaImage, Line, Rect, Text, Circle } from "react-konva";
import type Konva from "konva";
import type { FightCardKonvaElement } from "@/components/FightCardKonvaEditor";

const FONT = "system-ui, -apple-system, Segoe UI, sans-serif";
const ICON_COLOR = "#ff3b3b";
const ACCENT = "#ff9c1a";

export const FOOTER_CELL_W = 320;
export const FOOTER_CELL_H = 110;
export const SPONSORS_DESIGN_W = 960;
export const SPONSORS_DESIGN_H = 80;

export function formatFooterDay(ts: number) {
  return new Date(ts).toLocaleDateString("pt-BR", { day: "2-digit" });
}

export function formatFooterMonthName(ts: number) {
  return new Date(ts).toLocaleDateString("pt-BR", { month: "long" });
}

export function formatFooterTime(ts: number) {
  return new Date(ts).toLocaleTimeString("pt-BR", {
    hour: "2-digit",
    minute: "2-digit",
  });
}

export function splitLocationAndCity(raw: string | undefined): {
  location: string;
  city?: string;
} {
  const s = (raw ?? "").trim().replace(/\s+/g, " ");
  if (!s) return { location: "" };
  if (s.includes(" - ")) {
    const [a, b] = s.split(" - ").map((p) => p.trim());
    return { location: a || s, city: b || undefined };
  }
  if (s.includes(",")) {
    const [a, b] = s.split(",").map((p) => p.trim());
    return { location: a || s, city: b || undefined };
  }
  return { location: s };
}

/** Elementos de rodapé/patrocínios com posição padrão (editáveis no canvas). */
export function defaultFooterElements(opts?: { hasLocation?: boolean }): FightCardKonvaElement[] {
  const y = 1110;
  const items: FightCardKonvaElement[] = [
    {
      id: "footerDate",
      type: "footerDate",
      x: 60,
      y,
      width: FOOTER_CELL_W,
      height: FOOTER_CELL_H,
      zIndex: 100,
      draggable: true,
    },
    {
      id: "footerTime",
      type: "footerTime",
      x: 380,
      y,
      width: FOOTER_CELL_W,
      height: FOOTER_CELL_H,
      zIndex: 110,
      draggable: true,
    },
  ];
  if (opts?.hasLocation !== false) {
    items.push({
      id: "footerLocation",
      type: "footerLocation",
      x: 700,
      y,
      width: FOOTER_CELL_W,
      height: FOOTER_CELL_H,
      zIndex: 120,
      draggable: true,
    });
  }
  items.push({
    id: "sponsors",
    type: "sponsors",
    x: 60,
    y: 1210,
    width: SPONSORS_DESIGN_W,
    height: SPONSORS_DESIGN_H,
    zIndex: 130,
    draggable: true,
  });
  return items;
}

function useLoadedImages(urls: string[]) {
  const key = urls.join("\0");
  const [images, setImages] = useState<Array<HTMLImageElement | null>>([]);

  useEffect(() => {
    let cancelled = false;
    if (!key) {
      setImages((prev) => (prev.length === 0 ? prev : []));
      return;
    }
    const urlsToLoad = key.split("\0");
    void Promise.all(
      urlsToLoad.map(
        (url) =>
          new Promise<HTMLImageElement | null>((resolve) => {
            const img = new Image();
            img.crossOrigin = "anonymous";
            img.onload = () => resolve(img);
            img.onerror = () => resolve(null);
            img.src = url;
          }),
      ),
    ).then((loaded) => {
      if (!cancelled) setImages(loaded);
    });
    return () => {
      cancelled = true;
    };
  }, [key]);

  return images;
}

function containBox(
  img: HTMLImageElement,
  slotX: number,
  slotY: number,
  slotW: number,
  slotH: number,
) {
  const scale = Math.min(slotW / img.width, slotH / img.height);
  const w = img.width * scale;
  const h = img.height * scale;
  return {
    x: slotX + (slotW - w) / 2,
    y: slotY + (slotH - h) / 2,
    width: w,
    height: h,
  };
}

function CalendarIcon({ x, y, size }: { x: number; y: number; size: number }) {
  const r = Math.floor(size * 0.16);
  const lw = Math.max(2, Math.floor(size * 0.08));
  return (
    <Group x={x} y={y} listening={false}>
      <Rect width={size} height={size} cornerRadius={r} stroke={ICON_COLOR} strokeWidth={lw} />
      <Line points={[0, size * 0.32, size, size * 0.32]} stroke={ICON_COLOR} strokeWidth={lw} />
      {[0.28, 0.72].map((rx) => (
        <Rect
          key={rx}
          x={size * rx - lw / 2}
          y={-size * 0.05}
          width={lw}
          height={size * 0.18}
          cornerRadius={lw / 2}
          fill={ICON_COLOR}
        />
      ))}
      <Rect
        x={size * 0.28}
        y={size * 0.52}
        width={size * 0.08}
        height={size * 0.08}
        fill={ICON_COLOR}
      />
      <Rect
        x={size * 0.55}
        y={size * 0.52}
        width={size * 0.08}
        height={size * 0.08}
        fill={ICON_COLOR}
      />
    </Group>
  );
}

function ClockIcon({ x, y, size }: { x: number; y: number; size: number }) {
  const r = size / 2;
  const lw = Math.max(2, Math.floor(size * 0.08));
  return (
    <Group x={x} y={y} listening={false}>
      <Circle x={r} y={r} radius={r - lw} stroke={ICON_COLOR} strokeWidth={lw} />
      <Line points={[r, r, r, r - r * 0.45]} stroke={ICON_COLOR} strokeWidth={lw} lineCap="round" />
      <Line
        points={[r, r, r + r * 0.42, r + r * 0.12]}
        stroke={ICON_COLOR}
        strokeWidth={lw}
        lineCap="round"
      />
      <Circle x={r} y={r} radius={Math.max(2, r * 0.06)} fill={ICON_COLOR} />
    </Group>
  );
}

function PinIcon({ x, y, size }: { x: number; y: number; size: number }) {
  const cx = size / 2;
  const topCy = size * 0.38;
  const topR = size * 0.32;
  return (
    <Group x={x} y={y} listening={false}>
      <Circle x={cx} y={topCy} radius={topR} fill={ICON_COLOR} />
      <Line
        points={[
          cx - topR * 0.7,
          topCy + topR * 0.5,
          cx,
          size * 0.98,
          cx + topR * 0.7,
          topCy + topR * 0.5,
        ]}
        closed
        fill={ICON_COLOR}
      />
      <Circle x={cx} y={topCy} radius={topR * 0.45} fill="rgba(0,0,0,0.55)" />
    </Group>
  );
}

type KonvaPointerEvent = Konva.KonvaEventObject<MouseEvent | TouchEvent>;

type DraggableBlockProps = {
  el: FightCardKonvaElement;
  isSelected: boolean;
  designWidth: number;
  designHeight: number;
  onSelect: (id: string, e: KonvaPointerEvent) => void;
  onChangeElement: (id: string, patch: Partial<FightCardKonvaElement>) => void;
  registerNode: (id: string, node: Konva.Node | null) => void;
  onTransformEnd: (node: Konva.Node) => void;
  children: ReactNode;
};

function DraggableBlock({
  el,
  isSelected,
  designWidth,
  designHeight,
  onSelect,
  onChangeElement,
  registerNode,
  onTransformEnd,
  children,
}: DraggableBlockProps) {
  const scaleX = el.width / designWidth;
  const scaleY = el.height / designHeight;

  return (
    <Group
      id={el.id}
      name={el.id}
      x={el.x}
      y={el.y}
      rotation={el.rotation ?? 0}
      draggable={el.draggable ?? true}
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
        onTransformEnd(ev.target);
      }}
    >
      <Group scaleX={scaleX} scaleY={scaleY}>
        <Rect width={designWidth} height={designHeight} fill="rgba(0,0,0,0.001)" />
        {children}
      </Group>
      {isSelected ? (
        <Rect
          width={el.width}
          height={el.height}
          stroke="rgba(255,156,26,0.95)"
          strokeWidth={4}
          listening={false}
        />
      ) : null}
    </Group>
  );
}

export type FooterBlockProps = {
  el: FightCardKonvaElement;
  isSelected: boolean;
  eventDate: number;
  eventLocation?: string | null;
  sponsorLogoUrls: string[];
  showSponsors: boolean;
  showFooterDate: boolean;
  showFooterTime: boolean;
  showFooterLocation: boolean;
  onSelect: (id: string, e: KonvaPointerEvent) => void;
  onChangeElement: (id: string, patch: Partial<FightCardKonvaElement>) => void;
  registerNode: (id: string, node: Konva.Node | null) => void;
  onTransformEnd: (node: Konva.Node, el: FightCardKonvaElement) => void;
};

export function FightCardKonvaFooterBlock({
  el,
  isSelected,
  eventDate,
  eventLocation,
  sponsorLogoUrls,
  showSponsors,
  showFooterDate,
  showFooterTime,
  showFooterLocation,
  onSelect,
  onChangeElement,
  registerNode,
  onTransformEnd,
}: FooterBlockProps) {
  const day = formatFooterDay(eventDate);
  const month = formatFooterMonthName(eventDate);
  const time = formatFooterTime(eventDate);
  const { location, city } = useMemo(
    () => splitLocationAndCity(eventLocation ?? undefined),
    [eventLocation],
  );

  const sponsorUrls = useMemo(
    () => (showSponsors ? sponsorLogoUrls.filter(Boolean) : []),
    [showSponsors, sponsorLogoUrls],
  );
  const sponsorImages = useLoadedImages(sponsorUrls);

  const footerIconSize = 44;
  const footerLeftPad = 6;
  const footerTextGap = 14;
  const iconX = footerLeftPad;
  const textLeft = iconX + footerIconSize + footerTextGap;
  const textW = FOOTER_CELL_W - textLeft - footerLeftPad;

  const handleTransform = (node: Konva.Node) => onTransformEnd(node, el);

  if (el.type === "footerDate") {
    if (!showFooterDate) return null;
    return (
      <DraggableBlock
        el={el}
        isSelected={isSelected}
        designWidth={FOOTER_CELL_W}
        designHeight={FOOTER_CELL_H}
        onSelect={onSelect}
        onChangeElement={onChangeElement}
        registerNode={registerNode}
        onTransformEnd={handleTransform}
      >
        <CalendarIcon x={iconX} y={0} size={footerIconSize} />
        <Text
          x={textLeft}
          y={-8}
          text="DATA"
          fontSize={18}
          fontStyle="900"
          fontFamily={FONT}
          fill={ACCENT}
        />
        <Text
          x={textLeft}
          y={38}
          text={day}
          fontSize={56}
          fontStyle="900"
          fontFamily={FONT}
          fill="#ffffff"
        />
        <Text
          x={textLeft}
          y={82}
          text={`DE ${month.toUpperCase()}`}
          fontSize={18}
          fontStyle="900"
          fontFamily={FONT}
          fill="rgba(255,255,255,0.9)"
        />
      </DraggableBlock>
    );
  }

  if (el.type === "footerTime") {
    if (!showFooterTime) return null;
    return (
      <DraggableBlock
        el={el}
        isSelected={isSelected}
        designWidth={FOOTER_CELL_W}
        designHeight={FOOTER_CELL_H}
        onSelect={onSelect}
        onChangeElement={onChangeElement}
        registerNode={registerNode}
        onTransformEnd={handleTransform}
      >
        <ClockIcon x={iconX} y={0} size={footerIconSize} />
        <Text
          x={textLeft}
          y={-8}
          text="HORÁRIO"
          fontSize={18}
          fontStyle="900"
          fontFamily={FONT}
          fill={ACCENT}
        />
        <Text
          x={textLeft}
          y={38}
          text={time}
          fontSize={56}
          fontStyle="900"
          fontFamily={FONT}
          fill={ACCENT}
        />
      </DraggableBlock>
    );
  }

  if (el.type === "footerLocation") {
    if (!showFooterLocation || !location) return null;
    return (
      <DraggableBlock
        el={el}
        isSelected={isSelected}
        designWidth={FOOTER_CELL_W}
        designHeight={FOOTER_CELL_H}
        onSelect={onSelect}
        onChangeElement={onChangeElement}
        registerNode={registerNode}
        onTransformEnd={handleTransform}
      >
        <PinIcon x={iconX} y={0} size={footerIconSize} />
        <Text
          x={textLeft}
          y={-8}
          text="LOCAL:"
          fontSize={18}
          fontStyle="900"
          fontFamily={FONT}
          fill={ACCENT}
        />
        <Text
          x={textLeft}
          y={20}
          width={textW}
          text={location.toUpperCase()}
          fontSize={22}
          fontStyle="900"
          fontFamily={FONT}
          fill={ACCENT}
          ellipsis
        />
        {city ? (
          <Text
            x={textLeft}
            y={46}
            width={textW}
            text={`CIDADE DE ${city.toUpperCase()}`}
            fontSize={16}
            fontStyle="900"
            fontFamily={FONT}
            fill="rgba(255,255,255,0.9)"
            ellipsis
          />
        ) : null}
      </DraggableBlock>
    );
  }

  if (el.type === "sponsors") {
    if (!showSponsors || !sponsorImages.some(Boolean)) return null;
    const gap = 16;
    const loaded = sponsorImages.filter((img): img is HTMLImageElement => Boolean(img));
    const slotW = (SPONSORS_DESIGN_W - gap * (loaded.length - 1)) / Math.max(loaded.length, 1);
    let slot = 0;

    return (
      <DraggableBlock
        el={el}
        isSelected={isSelected}
        designWidth={SPONSORS_DESIGN_W}
        designHeight={SPONSORS_DESIGN_H}
        onSelect={onSelect}
        onChangeElement={onChangeElement}
        registerNode={registerNode}
        onTransformEnd={handleTransform}
      >
        {sponsorImages.map((img, i) => {
          if (!img) return null;
          const slotX = slot * (slotW + gap);
          const box = containBox(img, slotX, 0, slotW, SPONSORS_DESIGN_H);
          slot += 1;
          return (
            <KonvaImage
              key={sponsorUrls[i] ?? `sponsor-${i}`}
              image={img}
              x={box.x}
              y={box.y}
              width={box.width}
              height={box.height}
              listening={false}
            />
          );
        })}
      </DraggableBlock>
    );
  }

  return null;
}
