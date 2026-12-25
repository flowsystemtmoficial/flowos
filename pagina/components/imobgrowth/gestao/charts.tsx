// Gráficos em SVG do Mapeamento.
import { toNumber } from "@/lib/imob-gestao/business";
import { CRITERIA, obj, str, type Obj } from "@/lib/imob-gestao/mapping";

const COLORS = ["#38BDF8", "#A78BFA", "#34D399"];

/** TAM, SAM e SOM como círculos um dentro do outro. */
export function SizeCircles({ sizes }: { sizes: Obj }) {
  const levels = ["tam", "sam", "som"].map((k) => [k.toUpperCase(), str(obj(sizes[k]).valor)] as const);
  if (!levels.some(([, v]) => v)) return null;
  return (
    <svg viewBox="0 0 420 220" className="mx-auto w-full max-w-md" role="img" aria-label={levels.map(([k, v]) => `${k}: ${v || "sem valor"}`).join(", ")}>
      {levels.map(([name, value], i) => {
        const r = [105, 72, 40][i];
        return (
          <g key={name}>
            <circle cx={110} cy={215 - r} r={r} fill={COLORS[i]} fillOpacity={0.18} stroke={COLORS[i]} />
            <line x1={110} x2={230} y1={[30, 92, 160][i]} y2={[30, 92, 160][i]} stroke={COLORS[i]} strokeDasharray="3 3" />
            <text x={236} y={[34, 96, 164][i]} className="fill-current text-sm font-bold">{name}</text>
            <text x={236} y={[52, 114, 182][i]} className="fill-current text-xs">{value || "—"}</text>
          </g>
        );
      })}
    </svg>
  );
}

/** Radar dos dez critérios do Niche Score (0 a 5). */
export function ScoreRadar({ score }: { score: Obj }) {
  const point = (i: number, value: number) => {
    const angle = (Math.PI * 2 * i) / CRITERIA.length - Math.PI / 2;
    return [200 + Math.cos(angle) * value * 22, 150 + Math.sin(angle) * value * 22] as const;
  };
  const ring = (value: number) => CRITERIA.map((_, i) => point(i, value).join(",")).join(" ");
  const values = CRITERIA.map(([k]) => Math.min(5, Math.max(0, toNumber(score[k]))));
  return (
    <svg viewBox="0 0 400 300" className="mx-auto w-full max-w-lg" role="img" aria-label={CRITERIA.map(([, l], i) => `${l}: ${values[i]}`).join(", ")}>
      {[1, 2, 3, 4, 5].map((v) => <polygon key={v} points={ring(v)} fill="none" stroke="currentColor" strokeOpacity={0.15} />)}
      <polygon points={values.map((v, i) => point(i, v).join(",")).join(" ")} fill="#F59E0B" fillOpacity={0.3} stroke="#F59E0B" strokeWidth={2} />
      {CRITERIA.map(([k, label], i) => {
        const [x, y] = point(i, 5.6);
        return (
          <text key={k} x={x} y={y} textAnchor={x > 210 ? "start" : x < 190 ? "end" : "middle"} className="fill-current text-[10px]">
            {label} {values[i]}
          </text>
        );
      })}
    </svg>
  );
}
