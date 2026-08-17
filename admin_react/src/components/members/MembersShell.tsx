import type { ReactNode } from "react";
import { Users, AlertTriangle } from "lucide-react";
import { ModuleShell } from "@/components/layout/ModuleShell";
import { useMembersOverview } from "@/components/members/useMembersOverview";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";

type MembersShellProps = {
  children: ReactNode;
  headerActions?: ReactNode;
};

export function MembersShell({ children, headerActions }: MembersShellProps) {
  const { token } = useAuth();
  const { myCT } = useCt();
  const overview = useMembersOverview(token);

  const alert =
    !overview.isLoading && overview.instrutores.pending > 0 ? (
      <p className="text-xs font-bold flex items-center gap-1 text-amber-400">
        <AlertTriangle className="w-3.5 h-3.5" />
        {overview.instrutores.pending} instrutor
        {overview.instrutores.pending !== 1 ? "es" : ""} aguardando aprovação
      </p>
    ) : !overview.isLoading && overview.alunos.late > 0 ? (
      <p className="text-xs font-bold flex items-center gap-1 text-red-400">
        <AlertTriangle className="w-3.5 h-3.5" />
        {overview.alunos.late} aluno{overview.alunos.late !== 1 ? "s" : ""} inadimplente
        {overview.alunos.late !== 1 ? "s" : ""}
      </p>
    ) : undefined;

  return (
    <ModuleShell
      title="Membros"
      icon={Users}
      subtitle={
        myCT ? (
          <>
            Pessoas de <span className="font-semibold text-foreground">{myCT.name}</span> — alunos,
            instrutores e administradores.
          </>
        ) : (
          "Alunos, instrutores e administradores da academia."
        )
      }
      alert={alert}
      headerActions={
        headerActions ? <div className="hidden md:block shrink-0">{headerActions}</div> : undefined
      }
      compactMobile
      className="[&_h1]:text-lg md:[&_h1]:text-2xl [&_h1]:gap-2"
      contentClassName="pb-4 md:pb-0"
    >
      {children}
    </ModuleShell>
  );
}
