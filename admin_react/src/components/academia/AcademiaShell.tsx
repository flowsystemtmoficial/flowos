import type { ReactNode } from "react";
import { AlertTriangle, Dumbbell } from "lucide-react";
import { useAcademiaOverview } from "@/components/academia/useAcademiaOverview";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { ModuleShell } from "@/components/layout/ModuleShell";

interface AcademiaShellProps {
  children: ReactNode;
}

export function AcademiaShell({ children }: AcademiaShellProps) {
  const { token } = useAuth();
  const { myCT } = useCt();
  const overview = useAcademiaOverview(token);

  return (
    <ModuleShell
      title="Centro da Academia"
      icon={Dumbbell}
      subtitle={
        myCT ? (
          <>
            Grade, modalidades e operação de{" "}
            <span className="font-semibold text-foreground">{myCT.name}</span> — tudo conectado em
            um só lugar.
          </>
        ) : (
          "Turmas, modalidades e operação do seu Unidade em um só lugar."
        )
      }
      alert={
        !overview.isLoading && overview.summary.turmasEmAlerta > 0 ? (
          <p className="text-xs font-bold flex items-center gap-1 text-red-400">
            <AlertTriangle className="w-3.5 h-3.5" />
            {overview.summary.turmasEmAlerta} turma
            {overview.summary.turmasEmAlerta !== 1 ? "s" : ""} com inadimplência
          </p>
        ) : undefined
      }
      contentClassName="pb-4 md:pb-0"
      compactMobile
      className="[&_h1]:text-lg md:[&_h1]:text-2xl [&_h1]:gap-2"
    >
      {children}
    </ModuleShell>
  );
}
