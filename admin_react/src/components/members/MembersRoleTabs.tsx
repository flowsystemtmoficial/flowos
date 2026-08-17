import { Users, GraduationCap, ShieldCheck } from "lucide-react";
import { CardIconTabs, type CardIconTabItem } from "@/components/ui/CardIconTabs";
import type { MemberRoleFilter } from "@/lib/membersRoutes";

const ROLE_TABS: CardIconTabItem<MemberRoleFilter>[] = [
  { id: "all", label: "Todos", shortLabel: "Todos", icon: Users, accent: "orange" },
  { id: "student", label: "Alunos", shortLabel: "Alunos", icon: Users, accent: "blue" },
  {
    id: "instructor",
    label: "Instrutores",
    shortLabel: "Instr.",
    icon: GraduationCap,
    accent: "yellow",
  },
  {
    id: "admin",
    label: "Administradores",
    shortLabel: "Admins",
    icon: ShieldCheck,
    accent: "green",
  },
];

export type MembersRoleCounts = Record<MemberRoleFilter, number>;

type MembersRoleTabsProps = {
  activeRole: MemberRoleFilter;
  onRoleChange: (role: MemberRoleFilter) => void;
  counts: MembersRoleCounts;
  loading?: boolean;
};

export function MembersRoleTabs({
  activeRole,
  onRoleChange,
  counts,
  loading = false,
}: MembersRoleTabsProps) {
  return (
    <CardIconTabs
      items={ROLE_TABS}
      activeId={activeRole}
      onSelect={onRoleChange}
      cols={4}
      ariaLabel="Filtrar membros por papel"
      meta={(tab) => (
        <span className="text-[10px] tabular-nums opacity-70 text-muted-foreground">
          {loading ? "…" : counts[tab.id]}
        </span>
      )}
    />
  );
}
