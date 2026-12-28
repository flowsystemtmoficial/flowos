// Gráficos em SVG do Mapeamento.
import { toNumber } from "@/lib/gestao/business";
import { CRITERIA, type Obj } from "@/lib/gestao/mapping";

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
