import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { CreditCard, Loader2 } from "lucide-react";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";

export default function AdminConta() {
  const { adminPassword } = useAdminAuth();

  const platformSettings = useQuery(
    api.platformSettings.getPlatformSettings,
    adminPassword ? { adminPassword } : "skip",
  );

  if (!platformSettings && adminPassword) {
    return (
      <div className="flex items-center justify-center h-[400px]">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  return (
    <div className="space-y-8">
      <div className="flex flex-col gap-2">
        <h1 className="text-3xl font-bold text-white tracking-tight">Conta</h1>
        <p className="text-[#B8BDC7]">Configurações da plataforma.</p>
      </div>

      <div className="max-w-2xl space-y-6">
        <Card className="bg-card border-card-border rounded-2xl shadow-card">
          <CardHeader>
            <CardTitle className="text-white text-sm font-bold flex items-center gap-2">
              <CreditCard className="w-4 h-4 text-primary" />
              Plataforma
            </CardTitle>
            <CardDescription className="text-xs">
              Referência de preço para domínio customizado (cobrança manual pela equipe).
            </CardDescription>
          </CardHeader>
          <CardContent>
            <p className="text-sm text-muted-foreground">
              Valor de referência do domínio:{" "}
              <span className="font-bold text-foreground">
                R$ {platformSettings?.domain_monthly_price ?? 30}/mês
              </span>
            </p>
          </CardContent>
        </Card>
      </div>
    </div>
  );
}
