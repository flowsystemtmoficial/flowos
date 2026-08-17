import { AlertTriangle } from "lucide-react";

interface ModuleNotEnabledProps {
  moduleLabel: string;
  description?: string;
}

export function ModuleNotEnabled({ moduleLabel, description }: ModuleNotEnabledProps) {
  return (
    <div className="flex flex-col items-center justify-center min-h-[600px] text-center p-6">
      <div className="w-20 h-20 bg-orange-500/10 rounded-full flex items-center justify-center text-orange-500 mb-6">
        <AlertTriangle className="w-10 h-10" />
      </div>
      <h1 className="text-3xl font-black uppercase text-foreground mb-4 italic">
        Módulo Não Habilitado
      </h1>
      <p className="text-muted-foreground max-w-md text-lg font-medium">
        {description ??
          `O módulo de ${moduleLabel} (Beta) não está habilitado para o seu Unidade. Este é um recurso opcional e controlado.`}
      </p>
      <p className="text-muted-foreground/80 mt-2 text-sm">
        Caso tenha interesse em utilizar, entre em contato com a administração do FitFlow.
      </p>
    </div>
  );
}
