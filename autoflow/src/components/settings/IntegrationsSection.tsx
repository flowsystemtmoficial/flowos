import { useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { ChevronRight, CreditCard } from "lucide-react";
import { useLocation } from "wouter";
import { Badge } from "@/components/ui/badge";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Label } from "@/components/ui/label";
import { Switch } from "@/components/ui/switch";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { cn } from "@/lib/utils";
import { settingsRoutes } from "@/lib/settingsRoutes";

const profileCardClass =
  "bg-card border-card-border rounded-2xl shadow-card card-accent-top overflow-hidden";

export function IntegrationsSection() {
  const { user, token } = useAuth();
  const { toast } = useToast();
  const [, setLocation] = useLocation();
  const [savingReminders, setSavingReminders] = useState(false);

  const infinityPayAccount = useQuery(
    api.infinityPay.getMyAccount,
    token && user?.role === "admin" ? { token } : "skip",
  );
  const setDueRemindersEnabled = useMutation(api.infinityPay.setDueRemindersEnabled);

  const isConnected = !!infinityPayAccount;
  const remindersEnabled = infinityPayAccount?.dueRemindersEnabled !== false;

  const openInfinityPay = () => setLocation(settingsRoutes.infinityPay);

  return (
    <div className="space-y-6">
      <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-3 gap-4">
        <Card
          role="button"
          tabIndex={0}
          className={cn(
            profileCardClass,
            "card-hover-glow cursor-pointer transition-all hover:border-primary/30",
          )}
          onClick={openInfinityPay}
          onKeyDown={(e) => {
            if (e.key === "Enter" || e.key === " ") {
              e.preventDefault();
              openInfinityPay();
            }
          }}
        >
          <CardHeader className="pb-3">
            <div className="flex items-start justify-between gap-3">
              <div className="p-2 rounded-xl bg-primary/10 border border-primary/20 shrink-0">
                <CreditCard className="w-5 h-5 text-primary" />
              </div>
              <Badge
                variant="outline"
                className={cn(
                  "shrink-0 font-medium",
                  isConnected
                    ? "border-primary/30 text-primary bg-primary/10"
                    : "border-card-border text-muted-foreground",
                )}
              >
                {infinityPayAccount === undefined
                  ? "..."
                  : isConnected
                    ? `Conectado (@${infinityPayAccount.handle})`
                    : "Não configurado"}
              </Badge>
            </div>
            <CardTitle className="text-foreground text-lg pt-2">Infinity Pay</CardTitle>
            <CardDescription className="text-muted-foreground">
              Pix automático nas parcelas de vendas. O valor cai direto na sua conta InfinityPay.
            </CardDescription>
          </CardHeader>
          <CardContent className="pt-0">
            <div className="flex items-center justify-between text-sm text-primary font-medium">
              <span>{isConnected ? "Gerenciar configuração" : "Configurar passo a passo"}</span>
              <ChevronRight className="w-4 h-4" />
            </div>
          </CardContent>
        </Card>
      </div>

      {isConnected ? (
        <Card className={profileCardClass}>
          <CardHeader>
            <CardTitle className="text-foreground text-lg">Cobrança automática</CardTitle>
            <CardDescription className="text-muted-foreground">
              No dia do vencimento, enviamos e-mail ao cliente (se cadastrado) e um aviso no app
              para você cobrar no WhatsApp. O WhatsApp automático para o cliente não é feito pela
              InfinityPay — use o botão &quot;WhatsApp&quot; na parcela.
            </CardDescription>
          </CardHeader>
          <CardContent>
            <div className="flex items-center justify-between gap-4 rounded-xl border border-card-border bg-muted/10 p-4">
              <div className="space-y-1">
                <Label htmlFor="dueReminders" className="text-foreground font-medium">
                  Lembretes no vencimento
                </Label>
                <p className="text-sm text-muted-foreground">
                  Dispara todo dia às 05:00 (horário de Brasília).
                </p>
              </div>
              <Switch
                id="dueReminders"
                checked={remindersEnabled}
                disabled={!token || savingReminders || infinityPayAccount === undefined}
                onCheckedChange={async (enabled) => {
                  if (!token) return;
                  setSavingReminders(true);
                  try {
                    await setDueRemindersEnabled({ token, enabled });
                    toast({
                      title: enabled ? "Lembretes ativados" : "Lembretes desativados",
                    });
                  } catch (error: unknown) {
                    toast({
                      variant: "destructive",
                      title: "Erro ao salvar",
                      description:
                        error instanceof Error ? error.message : "Tente novamente",
                    });
                  } finally {
                    setSavingReminders(false);
                  }
                }}
              />
            </div>
          </CardContent>
        </Card>
      ) : null}
    </div>
  );
}
