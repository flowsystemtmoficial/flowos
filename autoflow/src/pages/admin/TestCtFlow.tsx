import React, { useState } from "react";
import { useLocation } from "wouter";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { useToast } from "@/hooks/use-toast";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import {
  FlaskConical,
  Loader2,
  Copy,
  ExternalLink,
  RefreshCcw,
  Link2,
  CheckCircle2,
  Zap,
  UserCheck,
  Activity,
  TrendingUp,
  ArrowRight,
} from "lucide-react";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { buildTenantLoginUrl, buildFirstAccessInviteUrl, adminPath } from "@/lib/urls";
import { cn } from "@/lib/utils";

type LatestTest = {
  leadId: Id<"crmLeads">;
  email: string;
  suggestedSubdomain: string;
  inviteToken: string;
};

type TestCtLeadItem = {
  _id: Id<"crmLeads">;
  name: string;
  email?: string;
  subdomain?: string;
  createdAt: number;
  ct?: { _id: Id<"cts">; name: string; subdomain?: string } | null;
  invitation?: { token: string; status: string } | null;
  pilotJourney?: Record<string, boolean>;
  onboardingStatus?: string | null;
};

const JOURNEY_STEPS = [
  { key: "accessCreated" as const, label: "Acesso criado", icon: Link2 },
  { key: "onboardingCompleted" as const, label: "Onboarding", icon: CheckCircle2 },
  { key: "linkSentToStudents" as const, label: "Link enviado", icon: ExternalLink },
  { key: "studentsRegistered" as const, label: "Alunos", icon: UserCheck },
  { key: "realPixHappened" as const, label: "Pix real", icon: Activity },
  { key: "willingToPay" as const, label: "Pagante", icon: TrendingUp },
];

async function copyToClipboard(text: string): Promise<boolean> {
  try {
    if (navigator.clipboard && window.isSecureContext) {
      await navigator.clipboard.writeText(text);
      return true;
    }
    const textArea = document.createElement("textarea");
    textArea.value = text;
    textArea.style.position = "fixed";
    textArea.style.left = "-999999px";
    document.body.appendChild(textArea);
    textArea.focus();
    textArea.select();
    const ok = document.execCommand("copy");
    textArea.remove();
    return ok;
  } catch {
    return false;
  }
}

export default function TestCtFlow() {
  const { adminPassword } = useAdminAuth();
  const { toast } = useToast();
  const [, setLocation] = useLocation();

  const testLeads = useQuery(
    api.crm.listTestCtLeads,
    adminPassword ? { adminPassword } : "skip",
  ) as TestCtLeadItem[] | undefined;

  const createTestCtFlow = useMutation(api.crm.createTestCtFlow);
  const resetLeadCtAndUser = useMutation(api.crm.resetLeadCtAndUser);

  const [isCreating, setIsCreating] = useState(false);
  const [latestTest, setLatestTest] = useState<LatestTest | null>(null);
  const [resettingId, setResettingId] = useState<Id<"crmLeads"> | null>(null);

  const handleCreate = async () => {
    if (!adminPassword) return;
    setIsCreating(true);
    try {
      const result = await createTestCtFlow({ adminPassword });
      setLatestTest({
        leadId: result.leadId,
        email: result.email,
        suggestedSubdomain: result.suggestedSubdomain,
        inviteToken: result.inviteToken,
      });
      toast({
        title: "CT de teste criado",
        description: "Abra o link de primeiro acesso para continuar o fluxo.",
      });
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao criar CT de teste",
        description: error instanceof Error ? error.message : "Tente novamente.",
      });
    } finally {
      setIsCreating(false);
    }
  };

  const handleCopyLink = async (token: string, email: string) => {
    const url = buildFirstAccessInviteUrl(token, email);
    const ok = await copyToClipboard(url);
    toast({
      title: ok ? "Link copiado" : "Não foi possível copiar",
      description: ok ? "Cole no navegador para testar o primeiro acesso." : url,
    });
  };

  const handleReset = async (leadId: Id<"crmLeads">) => {
    if (!adminPassword) return;
    const confirmed = window.confirm(
      "Isso apagará o CT vinculado, todos os dados e usuários admin deste teste. O lead voltará ao estado inicial. Continuar?",
    );
    if (!confirmed) return;

    setResettingId(leadId);
    try {
      await resetLeadCtAndUser({ adminPassword, leadId });
      if (latestTest?.leadId === leadId) setLatestTest(null);
      toast({
        title: "Teste resetado",
        description: "Você pode criar um novo CT de teste.",
      });
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao resetar",
        description: error instanceof Error ? error.message : "Tente novamente.",
      });
    } finally {
      setResettingId(null);
    }
  };

  if (!adminPassword) return null;

  const latestInviteUrl =
    latestTest?.inviteToken && latestTest?.email
      ? buildFirstAccessInviteUrl(latestTest.inviteToken, latestTest.email)
      : null;

  return (
    <div className="space-y-8 p-4 sm:p-14 max-w-5xl">
      <div className="flex flex-col gap-2">
        <h1 className="text-3xl font-bold text-white tracking-tight flex items-center gap-3">
          <FlaskConical className="w-8 h-8 text-primary" />
          CT de Teste
        </h1>
        <p className="text-[#B8BDC7]">
          Simule o fluxo real de novos CTs: convite, primeiro acesso e onboarding.
        </p>
      </div>

      <Card className="bg-card border-card-border rounded-2xl shadow-card">
        <CardHeader>
          <CardTitle className="text-white">Como funciona</CardTitle>
          <CardDescription className="text-[#B8BDC7]">
            Três passos para testar o mesmo caminho que um CT novo percorre na plataforma.
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-4">
          <ol className="space-y-3 text-sm text-[#B8BDC7]">
            <li className="flex gap-3">
              <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-primary/20 text-primary text-xs font-bold">
                1
              </span>
              <span>
                Clique em <strong className="text-white">Criar CT de teste</strong> — um lead e
                convite são gerados automaticamente.
              </span>
            </li>
            <li className="flex gap-3">
              <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-primary/20 text-primary text-xs font-bold">
                2
              </span>
              <span>
                Abra o link de <strong className="text-white">primeiro acesso</strong>, preencha nome,
                senha, nome da casa de leilão e subdomínio.
              </span>
            </li>
            <li className="flex gap-3">
              <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-primary/20 text-primary text-xs font-bold">
                3
              </span>
              <span>
                Complete o <strong className="text-white">onboarding</strong> no subdomínio do CT e
                acompanhe a jornada aqui em tempo real.
              </span>
            </li>
          </ol>

          <Button
            onClick={() => void handleCreate()}
            disabled={isCreating}
            className="bg-primary hover:brightness-110 text-white font-bold"
          >
            {isCreating ? (
              <>
                <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                Criando...
              </>
            ) : (
              <>
                <FlaskConical className="w-4 h-4 mr-2" />
                Criar CT de teste
              </>
            )}
          </Button>
        </CardContent>
      </Card>

      {latestTest && latestInviteUrl && (
        <Card className="bg-[#0F0F0F] border-primary/30 rounded-2xl">
          <CardHeader>
            <CardTitle className="text-white text-lg">Último teste criado</CardTitle>
            <CardDescription className="text-[#B8BDC7]">
              Use o link abaixo para simular o primeiro acesso do dono do CT.
            </CardDescription>
          </CardHeader>
          <CardContent className="space-y-4">
            <div className="grid gap-3 sm:grid-cols-2 text-sm">
              <div>
                <p className="text-xs uppercase text-[#6A7180] font-bold mb-1">E-mail</p>
                <p className="text-white font-mono">{latestTest.email}</p>
              </div>
              <div>
                <p className="text-xs uppercase text-[#6A7180] font-bold mb-1">Subdomínio sugerido</p>
                <p className="text-white font-mono">{latestTest.suggestedSubdomain}</p>
              </div>
            </div>

            <div className="rounded-lg bg-black/40 border border-white/10 p-3">
              <p className="text-xs uppercase text-[#6A7180] font-bold mb-2">Link de primeiro acesso</p>
              <p className="text-xs text-slate-300 break-all font-mono">{latestInviteUrl}</p>
            </div>

            <div className="flex flex-wrap gap-2">
              <Button
                variant="outline"
                className="border-card-border"
                onClick={() =>
                  void handleCopyLink(latestTest.inviteToken, latestTest.email)
                }
              >
                <Copy className="w-4 h-4 mr-2" />
                Copiar link
              </Button>
              <Button
                variant="outline"
                className="border-card-border"
                onClick={() => window.open(latestInviteUrl, "_blank")}
              >
                <ExternalLink className="w-4 h-4 mr-2" />
                Abrir primeiro acesso
              </Button>
              <Button
                variant="ghost"
                className="text-slate-400 hover:text-white"
                onClick={() => setLocation(adminPath(`/crm/leads/${latestTest.leadId}`))}
              >
                Ver no CRM
                <ArrowRight className="w-4 h-4 ml-2" />
              </Button>
            </div>
          </CardContent>
        </Card>
      )}

      <Card className="bg-card border-card-border rounded-2xl shadow-card">
        <CardHeader>
          <CardTitle className="text-white">Testes ativos</CardTitle>
          <CardDescription className="text-[#B8BDC7]">
            Histórico de CTs criados para teste interno.
          </CardDescription>
        </CardHeader>
        <CardContent>
          {!testLeads ? (
            <div className="flex justify-center py-12">
              <Loader2 className="w-8 h-8 animate-spin text-primary" />
            </div>
          ) : testLeads.length === 0 ? (
            <p className="text-[#B8BDC7] text-sm py-6 text-center">
              Nenhum CT de teste ainda. Clique em &quot;Criar CT de teste&quot; para começar.
            </p>
          ) : (
            <div className="space-y-4">
              {testLeads.map((item) => {
                const inviteUrl =
                  item.invitation?.token && item.email
                    ? buildFirstAccessInviteUrl(item.invitation.token, item.email)
                    : null;
                const ctUrl = item.subdomain
                  ? buildTenantLoginUrl(item.subdomain)
                  : null;

                return (
                  <div
                    key={item._id}
                    className="rounded-xl border border-white/10 bg-[#0F0F0F] p-4 space-y-4"
                  >
                    <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-3">
                      <div>
                        <p className="font-semibold text-white">{item.name}</p>
                        <p className="text-xs text-[#6A7180] font-mono mt-0.5">{item.email}</p>
                        <p className="text-xs text-[#6A7180] mt-1">
                          Criado em{" "}
                          {format(item.createdAt, "dd/MM/yyyy HH:mm", { locale: ptBR })}
                        </p>
                        {item.ct && (
                          <Badge variant="outline" className="mt-2 border-green-500/30 text-green-400">
                            CT ativo: {item.ct.name}
                            {item.ct.subdomain ? ` (${item.ct.subdomain})` : ""}
                          </Badge>
                        )}
                      </div>
                      <div className="flex flex-wrap gap-2">
                        {inviteUrl && !item.ct && (
                          <>
                            <Button
                              size="sm"
                              variant="outline"
                              className="border-card-border h-8"
                              onClick={() =>
                                item.invitation?.token &&
                                item.email &&
                                void handleCopyLink(item.invitation.token, item.email)
                              }
                            >
                              <Copy className="w-3.5 h-3.5 mr-1.5" />
                              Copiar link
                            </Button>
                            <Button
                              size="sm"
                              variant="outline"
                              className="border-card-border h-8"
                              onClick={() => window.open(inviteUrl, "_blank")}
                            >
                              <ExternalLink className="w-3.5 h-3.5 mr-1.5" />
                              Primeiro acesso
                            </Button>
                          </>
                        )}
                        {ctUrl && (
                          <Button
                            size="sm"
                            variant="outline"
                            className="border-card-border h-8"
                            onClick={() => window.open(ctUrl, "_blank")}
                          >
                            <ExternalLink className="w-3.5 h-3.5 mr-1.5" />
                            Abrir CT
                          </Button>
                        )}
                        <Button
                          size="sm"
                          variant="ghost"
                          className="h-8 text-slate-400 hover:text-white"
                          onClick={() => setLocation(adminPath(`/crm/leads/${item._id}`))}
                        >
                          CRM
                        </Button>
                        <Button
                          size="sm"
                          variant="ghost"
                          className="h-8 text-red-400 hover:text-red-300 hover:bg-red-500/10"
                          disabled={resettingId === item._id}
                          onClick={() => void handleReset(item._id)}
                        >
                          {resettingId === item._id ? (
                            <Loader2 className="w-3.5 h-3.5 animate-spin" />
                          ) : (
                            <>
                              <RefreshCcw className="w-3.5 h-3.5 mr-1.5" />
                              Resetar
                            </>
                          )}
                        </Button>
                      </div>
                    </div>

                    <div className="flex flex-wrap gap-2">
                      {JOURNEY_STEPS.map((step) => {
                        const ok = item.pilotJourney?.[step.key];
                        const Icon = step.icon;
                        return (
                          <Badge
                            key={step.key}
                            variant="outline"
                            className={cn(
                              "text-xs gap-1",
                              ok
                                ? "border-green-500/40 text-green-400 bg-green-500/10"
                                : "border-white/10 text-[#6A7180]",
                            )}
                          >
                            <Icon className="w-3 h-3" />
                            {step.label}
                          </Badge>
                        );
                      })}
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </CardContent>
      </Card>
    </div>
  );
}
