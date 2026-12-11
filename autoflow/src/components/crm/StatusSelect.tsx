import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { CRM_LEAD_STATUSES, STATUS_LABELS } from "@/lib/crm/constants";

type Props = {
  value: string;
  onValueChange: (v: string) => void;
  className?: string;
};

export function StatusSelect({ value, onValueChange, className }: Props) {
  return (
    <Select value={value} onValueChange={onValueChange}>
      <SelectTrigger className={className}>
        <SelectValue placeholder="Status" />
      </SelectTrigger>
      <SelectContent>
        {CRM_LEAD_STATUSES.map((s) => (
          <SelectItem key={s} value={s}>
            {STATUS_LABELS[s]}
          </SelectItem>
        ))}
      </SelectContent>
    </Select>
  );
}

