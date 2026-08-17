import { cn } from "@/lib/utils";
import {
  formatCategoryDisplayName,
  formatCategoryScheduleAudience,
  formatCategoryScheduleDays,
  formatCategoryScheduleTime,
  type CategoryScheduleFields,
} from "@/lib/categories";

type RegistrationScheduleTableProps = {
  rows: CategoryScheduleFields[];
  getRowKey: (cat: CategoryScheduleFields, index: number) => string;
  portal?: boolean;
  className?: string;
  scrollable?: boolean;
};

export function RegistrationScheduleTable({
  rows,
  getRowKey,
  portal = false,
  className,
  scrollable = false,
}: RegistrationScheduleTableProps) {
  if (rows.length === 0) return null;

  const showAudience = rows.some((cat) => formatCategoryScheduleAudience(cat) != null);
  const borderClass = portal ? "border-white/10" : "border-border/60";
  const rowBorderClass = portal ? "border-white/5" : "border-border/40";

  return (
    <div
      className={cn(
        "overflow-x-auto",
        scrollable && "max-h-[min(320px,50vh)] overflow-y-auto overscroll-contain pr-1 -mr-1",
        className,
      )}
    >
      <table className="w-full min-w-[260px] border-collapse text-left">
        <thead>
          <tr className={cn("border-b", borderClass)}>
            <th className="pb-2 pr-3 text-[10px] font-bold uppercase tracking-wide text-muted-foreground">
              Modalidade
            </th>
            <th className="pb-2 pr-3 text-[10px] font-bold uppercase tracking-wide text-muted-foreground">
              Dias
            </th>
            <th className="pb-2 pr-3 text-[10px] font-bold uppercase tracking-wide text-muted-foreground">
              Horário
            </th>
            {showAudience ? (
              <th className="pb-2 text-[10px] font-bold uppercase tracking-wide text-muted-foreground">
                Público
              </th>
            ) : null}
          </tr>
        </thead>
        <tbody>
          {rows.map((cat, index) => {
            const audience = formatCategoryScheduleAudience(cat);
            return (
              <tr
                key={getRowKey(cat, index)}
                className={cn("border-b last:border-0", rowBorderClass)}
              >
                <td className="py-2 pr-3 align-top text-xs font-semibold text-foreground">
                  {formatCategoryDisplayName(cat)}
                </td>
                <td className="py-2 pr-3 align-top text-xs text-muted-foreground">
                  {formatCategoryScheduleDays(cat)}
                </td>
                <td className="py-2 pr-3 align-top text-xs tabular-nums text-muted-foreground whitespace-nowrap">
                  {formatCategoryScheduleTime(cat)}
                </td>
                {showAudience ? (
                  <td className="py-2 align-top text-xs text-muted-foreground">
                    {audience ?? "—"}
                  </td>
                ) : null}
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}
