import { Group, Rect, Text } from "react-konva";
import type Konva from "konva";
import type { FightCardKonvaElement } from "@/components/FightCardKonvaEditor";
import { getCityTitleFontFamily } from "@/lib/fightCardTitleFonts";

const NAME_FONT_FAMILY = getCityTitleFontFamily("impact-italic");
const DESIGN_W = 460;
const DESIGN_H = 120;

function measureTextWidth(
  text: string,
  fontSize: number,
  fontFamily: string,
  fontStyle: string,
): number {
  if (typeof document === "undefined") return text.length * fontSize * 0.55;
  const canvas = document.createElement("canvas");
  const ctx = canvas.getContext("2d");
  if (!ctx) return text.length * fontSize * 0.55;
  const style = fontStyle && fontStyle !== "normal" ? `${fontStyle} ` : "";
  ctx.font = `${style}${fontSize}px ${fontFamily}`;
  return ctx.measureText(text).width;
}

function fitSingleLineFontSize(
  text: string,
  baseFontSize: number,
  fontFamily: string,
  fontStyle: string,
  maxWidth: number,
): { fontSize: number; textWidth: number } {
  let fontSize = baseFontSize;
  let textWidth = measureTextWidth(text, fontSize, fontFamily, fontStyle);
  const minFontSize = Math.max(20, Math.floor(baseFontSize * 0.5));
  while (textWidth > maxWidth && fontSize > minFontSize) {
    fontSize -= 1;
    textWidth = measureTextWidth(text, fontSize, fontFamily, fontStyle);
  }
  return { fontSize, textWidth };
}

export function splitFighterName(name: string): { first: string; rest?: string } {
  const parts = (name ?? "").trim().split(/\s+/).filter(Boolean);
  if (!parts.length) return { first: "" };
  if (parts.length === 1) return { first: parts[0].toUpperCase() };
  return {
    first: parts[0].toUpperCase(),
    rest: parts.slice(1).join(" ").toUpperCase(),
  };
}

type KonvaPointerEvent = Konva.KonvaEventObject<MouseEvent | TouchEvent>;

type Props = {
  el: FightCardKonvaElement;
  fullName: string;
  accentColor: string;
  isSelected: boolean;
  /** Nome inteiro em uma linha (card paisagem). */
  singleLine?: boolean;
  onSelect: (id: string, e: KonvaPointerEvent) => void;
  onChangeElement: (id: string, patch: Partial<FightCardKonvaElement>) => void;
  registerNode: (id: string, node: Konva.Node | null) => void;
  onTransformEnd: (node: Konva.Node, el: FightCardKonvaElement) => void;
};

export function FightCardKonvaFighterName({
  el,
  fullName,
  accentColor,
  isSelected,
  singleLine = false,
  onSelect,
  onChangeElement,
  registerNode,
  onTransformEnd,
}: Props) {
  const locked = el.draggable === false;
  const { first, rest } = splitFighterName(fullName);
  const fontSize = el.fontSize ?? 56;
  const lineStep = fontSize * 1.02;
  const scaleX = el.width / DESIGN_W;
  const scaleY = el.height / DESIGN_H;

  if (singleLine) {
    const displayText = (fullName ?? "").trim().toUpperCase();
    const fontFamily = el.fontFamily ?? NAME_FONT_FAMILY;
    const fontStyle = el.fontStyle ?? "normal";
    const maxWidth = el.width * 0.98;
    const { fontSize: fittedSize, textWidth } = fitSingleLineFontSize(
      displayText,
      fontSize,
      fontFamily,
      fontStyle,
      maxWidth,
    );

    return (
      <Group
        id={el.id}
        name={el.id}
        x={el.x}
        y={el.y}
        rotation={el.rotation ?? 0}
        draggable={false}
        listening={false}
        ref={(node) => registerNode(el.id, node)}
      >
        <Text
          x={(el.width - textWidth) / 2}
          y={(el.height - fittedSize) / 2}
          text={displayText}
          fontSize={fittedSize}
          fontStyle={fontStyle}
          fontFamily={fontFamily}
          fill={el.fill ?? "#ffffff"}
        />
      </Group>
    );
  }

  return (
    <Group
      id={el.id}
      name={el.id}
      x={el.x}
      y={el.y}
      rotation={el.rotation ?? 0}
      draggable={!locked && (el.draggable ?? true)}
      ref={(node) => registerNode(el.id, node)}
      onClick={
        locked
          ? undefined
          : (e) => {
              e.cancelBubble = true;
              onSelect(el.id, e);
            }
      }
      onTap={
        locked
          ? undefined
          : (e) => {
              e.cancelBubble = true;
              onSelect(el.id, e);
            }
      }
      onDragEnd={
        locked
          ? undefined
          : (ev) => {
              onChangeElement(el.id, { x: ev.target.x(), y: ev.target.y() });
            }
      }
      onTransformEnd={
        locked
          ? undefined
          : (ev) => {
              onTransformEnd(ev.target, el);
            }
      }
    >
      <Group scaleX={scaleX} scaleY={scaleY}>
        <Rect width={DESIGN_W} height={DESIGN_H} fill="rgba(0,0,0,0.001)" />
        <Text
          x={0}
          y={0}
          width={DESIGN_W}
          text={first}
          fontSize={fontSize}
          fontStyle="italic"
          fontFamily={NAME_FONT_FAMILY}
          fill="#ffffff"
          align={el.align ?? "center"}
        />
        {rest ? (
          <Text
            x={0}
            y={lineStep}
            width={DESIGN_W}
            text={rest}
            fontSize={fontSize}
            fontStyle="italic"
            fontFamily={NAME_FONT_FAMILY}
            fill={accentColor}
            align={el.align ?? "center"}
          />
        ) : null}
      </Group>
      {isSelected && !locked ? (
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
