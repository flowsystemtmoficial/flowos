import {
  BarChart,
  Bar,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  ResponsiveContainer,
  Cell,
} from "recharts";

type FunnelStep = {
  key: string;
  label: string;
  count: number;
  conversionRate: number;
};

type Props = { steps: FunnelStep[] };

const COLORS = [
  "#3b82f6",
  "#6366f1",
  "#8b5cf6",
  "#a855f7",
  "#10b981",
  "#14b8a6",
  "#22c55e",
  "#047857",
];

export function CrmFunnelChart({ steps }: Props) {
  const data = steps.filter((s) => s.key !== "total");

  return (
    <ResponsiveContainer width="100%" height={280}>
      <BarChart data={data} layout="vertical" margin={{ left: 120 }}>
        <CartesianGrid strokeDasharray="3 3" />
        <XAxis type="number" />
        <YAxis type="category" dataKey="label" width={110} tick={{ fontSize: 11 }} />
        <Tooltip
          formatter={(value: number, _name, props) => {
            const rate = props.payload?.conversionRate;
            return [`${value} (${rate}% conv.)`, "Leads"];
          }}
        />
        <Bar dataKey="count" radius={[0, 4, 4, 0]}>
          {data.map((_, i) => (
            <Cell key={i} fill={COLORS[i % COLORS.length]} />
          ))}
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
}

