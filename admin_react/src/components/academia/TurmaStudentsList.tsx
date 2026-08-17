import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { MemberListItem } from "@/components/members/MemberListItem";
import { Skeleton } from "@/components/ui/skeleton";

type TurmaStudentsListProps = {
  categoryId: Id<"categories">;
};

export function TurmaStudentsList({ categoryId }: TurmaStudentsListProps) {
  const { token } = useAuth();

  const students = useQuery(api.members.listByCategory, token ? { token, categoryId } : "skip");

  if (students === undefined) {
    return (
      <div className="p-3 space-y-2">
        {Array.from({ length: 4 }).map((_, i) => (
          <Skeleton key={i} className="h-[52px] w-full rounded-lg" />
        ))}
      </div>
    );
  }

  if (students.length === 0) {
    return (
      <div className="p-8 text-center text-muted-foreground text-sm">Nenhum aluno nesta turma.</div>
    );
  }

  return (
    <ul className="divide-y divide-card-border">
      {students.map((member) => (
        <MemberListItem key={member._id} member={member} />
      ))}
    </ul>
  );
}
