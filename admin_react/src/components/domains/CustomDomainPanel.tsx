import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Separator } from "@/components/ui/separator";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { cn } from "@/lib/utils";
import { useCustomDomain } from "@/hooks/use-custom-domain";
import {
  Building2,
  Check,
  AlertCircle,
  Clock,
  CreditCard,
  Loader2,
  Save,
  Shield,
  Zap,
  QrCode,
  Copy,
  CheckCircle2,
  Link2,
} from "lucide-react";

const inputClass =
  "h-10 bg-card border-card-border text-foreground placeholder:text-muted-foreground focus-visible:ring-orange-500/30";

const TIMELINE_STEPS = [
  { label: "Escolher domínio", description: "Verifique disponibilidade" },
  { label: "Pagamento", description: "Pix" },
  { label: "Configuração", description: "DNS pela equipe FitFlow" },
  { label: "Ativo", description: "Domínio no ar" },
];

export function CustomDomainPanel() {
  const d = useCustomDomain();

  return (
    <>
      <Dialog open={d.showPaymentModal} onOpenChange={d.setShowPaymentModal}>
        <DialogContent className="w-[95%] sm:max-w-[520px] max-h-[90vh] overflow-y-auto rounded-2xl border-card-border bg-card p-0 shadow-2xl">
          <div className="h-1.5 bg-linear-to-r from-orange-400 to-orange-600" />
          <div className="p-6 sm:p-8">
            {d.isDomainPixView ? (
              <div className="space-y-4">
                {d.effectivePixData?.qr_code_base64 && (
                  <div className="bg-white p-4 rounded-2xl shadow-inner mx-auto w-fit">
                    <img
                      src={`data:image/png;base64,${d.effectivePixData.qr_code_base64}`}
                      alt="QR Code Pix do domínio"
                      className="w-60 h-60"
                    />
                  </div>
                )}

                <Button
                  type="button"
                  variant="outline"
                  onClick={() => d.setShowDomainPixCopyPaste((v) => !v)}
                  className="w-full h-11 rounded-xl text-xs font-bold border-card-border"
                >
                  {d.showDomainPixCopyPaste
                    ? "Esconder código copia e cola"
                    : "Mostrar código copia e cola"}
                </Button>

                {d.showDomainPixCopyPaste && d.effectivePixData?.qr_code && (
                  <div className="space-y-2">
                    <Label className="text-xs uppercase tracking-wider text-muted-foreground">
                      Pix copia e cola
                    </Label>
                    <div className="relative">
                      <Input
                        readOnly
                        value={d.effectivePixData.qr_code}
                        className={cn(inputClass, "pr-12 text-xs")}
                      />
                      <Button
                        type="button"
                        variant="ghost"
                        size="icon"
                        onClick={d.copyDomainPixCode}
                        className="absolute right-1 top-1/2 -translate-y-1/2 h-8 w-8 text-muted-foreground hover:text-foreground"
                        title="Copiar código Pix"
                      >
                        {d.domainPixCopied ? (
                          <Check className="w-4 h-4 text-green-500" />
                        ) : (
                          <Copy className="w-4 h-4" />
                        )}
                      </Button>
                    </div>
                  </div>
                )}

                <DialogFooter className="flex-col sm:flex-col gap-3">
                  <Button
                    onClick={() => d.setShowPaymentModal(false)}
                    variant={d.domainPaymentSuccess ? "default" : "outline"}
                    className={cn(
                      "w-full h-12 rounded-xl text-sm font-bold",
                      d.domainPaymentSuccess
                        ? "bg-green-600 hover:bg-green-700"
                        : "border-card-border hover:bg-muted/30",
                    )}
                  >
                    {d.domainPaymentSuccess ? "Fechar" : "Continuar depois"}
                  </Button>
                </DialogFooter>
              </div>
            ) : (
              <>
                <DialogHeader className="mb-6">
                  <div className="w-12 h-12 bg-orange-500/10 rounded-full flex items-center justify-center mb-4">
                    <Shield className="w-6 h-6 text-orange-500" />
                  </div>
                  <DialogTitle className="text-2xl font-bold text-foreground tracking-tight">
                    Ativar Domínio Customizado
                  </DialogTitle>
                  <DialogDescription className="text-muted-foreground text-sm">
                    Eleve o nível da sua academia com um endereço profissional na internet.
                  </DialogDescription>
                </DialogHeader>

                <div className="space-y-6">
                  <div className="bg-muted/20 border border-card-border rounded-2xl p-4 space-y-4">
                    <div className="flex justify-between items-start">
                      <div>
                        <h4 className="text-[10px] font-bold text-foreground uppercase tracking-wider">
                          Assinatura mensal
                        </h4>
                        <p className="text-[10px] text-muted-foreground mt-1">
                          Domínio:{" "}
                          <span className="text-orange-500 font-mono">{d.customDomain}</span>
                        </p>
                      </div>
                      <div className="text-right">
                        <span className="text-3xl font-black text-foreground">
                          R$ {d.platformSettings?.domain_monthly_price ?? 30}
                        </span>
                        <span className="text-[10px] text-muted-foreground">/mês</span>
                      </div>
                    </div>

                    <Separator className="bg-card-border" />

                    <ul className="space-y-3">
                      {[
                        "Registro do domínio (.com.br)",
                        "Configuração técnica de DNS",
                        "Certificado de Segurança SSL (HTTPS)",
                        "Suporte prioritário para domínios",
                      ].map((feature, i) => (
                        <li
                          key={i}
                          className="flex items-center gap-2 text-xs text-muted-foreground"
                        >
                          <Check className="w-3.5 h-3.5 text-green-500" />
                          {feature}
                        </li>
                      ))}
                    </ul>
                  </div>

                  <div className="grid grid-cols-2 gap-3">
                    <div className="p-3 rounded-xl bg-blue-500/5 border border-blue-500/10 flex flex-col gap-2">
                      <Zap className="w-4 h-4 text-blue-500" />
                      <span className="text-[10px] font-bold text-foreground uppercase tracking-tighter">
                        Mais Autoridade
                      </span>
                      <p className="text-[9px] text-muted-foreground">
                        Sua marca transmitindo confiança.
                      </p>
                    </div>
                    <div className="p-3 rounded-xl bg-purple-500/5 border border-purple-500/10 flex flex-col gap-2">
                      <Shield className="w-4 h-4 text-purple-500" />
                      <span className="text-[10px] font-bold text-foreground uppercase tracking-tighter">
                        Site Seguro
                      </span>
                      <p className="text-[9px] text-muted-foreground">
                        Criptografia SSL inclusa no plano.
                      </p>
                    </div>
                  </div>

                  <DialogFooter className="flex-col sm:flex-col gap-3">
                    <Button
                      onClick={d.confirmPaymentAndRequest}
                      disabled={d.isRequestingDomain}
                      className="w-full h-12 rounded-xl text-sm gap-2 btn-primary-glow bg-primary hover:bg-primary/90 font-bold"
                    >
                      {d.isRequestingDomain ? (
                        <Loader2 className="w-4 h-4 animate-spin" />
                      ) : (
                        <CreditCard className="w-4 h-4" />
                      )}
                      Assinar e Ativar Agora
                    </Button>
                    <p className="text-[9px] text-center text-muted-foreground px-4">
                      Ao clicar em assinar, você concorda com os termos de uso. O pagamento será
                      processado via Pix.
                    </p>
                  </DialogFooter>
                </div>
              </>
            )}
          </div>
        </DialogContent>
      </Dialog>

      <div className="space-y-6">
        {d.timelineStep < TIMELINE_STEPS.length && (
          <Card className="bg-card border-card-border rounded-2xl shadow-card card-accent-top">
            <CardHeader>
              <CardTitle className="text-foreground flex items-center gap-2 text-sm">
                <Link2 className="w-4 h-4 text-orange-500" />
                Progresso
              </CardTitle>
              <CardDescription className="text-xs">
                Status atual: {d.paymentStatusLabel}
              </CardDescription>
            </CardHeader>
            <CardContent>
              <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
                {TIMELINE_STEPS.map((step, index) => {
                  const stepNum = index + 1;
                  const done = d.timelineStep >= stepNum;
                  const current = d.timelineStep === stepNum;
                  return (
                    <div
                      key={step.label}
                      className={cn(
                        "rounded-xl border p-3 text-center transition-colors",
                        done
                          ? "border-green-500/30 bg-green-500/5"
                          : "border-card-border bg-muted/10",
                        current && "ring-1 ring-orange-500/40",
                      )}
                    >
                      <div
                        className={cn(
                          "w-6 h-6 rounded-full mx-auto mb-2 flex items-center justify-center text-[10px] font-bold",
                          done ? "bg-green-500 text-white" : "bg-muted text-muted-foreground",
                        )}
                      >
                        {done ? <Check className="w-3 h-3" /> : stepNum}
                      </div>
                      <p className="text-[10px] font-bold text-foreground">{step.label}</p>
                      <p className="text-[9px] text-muted-foreground mt-0.5">{step.description}</p>
                    </div>
                  );
                })}
              </div>
            </CardContent>
          </Card>
        )}

        {!d.isSubdomainComplete && (
          <Card className="bg-card border-card-border rounded-2xl shadow-card">
            <CardHeader>
              <CardTitle className="text-foreground text-sm font-bold">
                Subdomínio FitFlow
              </CardTitle>
              <CardDescription className="text-xs">
                Endereço gratuito no domínio da plataforma.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-3">
              <Label htmlFor="subdomain" className="text-muted-foreground text-xs">
                Subdomínio
              </Label>
              <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2">
                <Input
                  id="subdomain"
                  value={d.subdomain}
                  onChange={(e) =>
                    d.setSubdomain(e.target.value.toLowerCase().replace(/[^a-z0-9-]/g, ""))
                  }
                  className={inputClass}
                  placeholder="ex: ctfight"
                />
                <span className="text-sm text-muted-foreground font-medium whitespace-nowrap px-1">
                  .fightflowtm.com.br
                </span>
                <Button
                  onClick={d.handleSaveSubdomain}
                  disabled={d.isSavingSubdomain}
                  className="h-10 btn-primary-glow bg-primary hover:bg-primary/90 shrink-0 gap-2"
                >
                  {d.isSavingSubdomain ? (
                    <Loader2 className="w-4 h-4 animate-spin" />
                  ) : (
                    <Save className="w-4 h-4" />
                  )}
                  Salvar
                </Button>
              </div>
            </CardContent>
          </Card>
        )}

        <Card className="bg-card border-card-border rounded-2xl shadow-card">
          <CardHeader>
            <CardTitle className="text-foreground flex items-center gap-2 text-sm">
              <Building2 className="w-4 h-4 text-orange-500" />
              Domínio próprio
              <span className="text-[10px] bg-blue-500/10 text-blue-500 px-2 py-0.5 rounded-full border border-blue-500/20">
                PRO
              </span>
            </CardTitle>
            <CardDescription className="text-xs">
              Use seu próprio endereço (ex: www.suaacademia.com.br).
            </CardDescription>
          </CardHeader>
          <CardContent className="space-y-3">
            <div className="flex flex-col gap-2">
              <div className="flex items-center gap-2">
                <div className="relative flex-1">
                  <Building2 className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#6A7180]" />
                  <Input
                    id="customDomain"
                    value={d.customDomain}
                    onChange={(e) => d.setCustomDomain(e.target.value.toLowerCase().trim())}
                    disabled={
                      d.myCT?.customDomainStatus === "pending" ||
                      d.myCT?.customDomainStatus === "active"
                    }
                    className={cn(
                      inputClass,
                      "pl-10",
                      d.domainStatus === "available" && "border-green-500/50",
                      d.domainStatus === "unavailable" && "border-red-500/50",
                      (d.myCT?.customDomainStatus === "pending" ||
                        d.myCT?.customDomainStatus === "active") &&
                        "opacity-50",
                    )}
                    placeholder="ex: www.suaacademia.com.br"
                  />
                  <div className="absolute right-3 top-1/2 -translate-y-1/2 flex items-center">
                    {d.isCheckingDomain && (
                      <Loader2 className="w-4 h-4 animate-spin text-muted-foreground" />
                    )}
                    {!d.isCheckingDomain && d.domainStatus === "available" && (
                      <Check className="w-4 h-4 text-green-500" />
                    )}
                    {!d.isCheckingDomain && d.domainStatus === "unavailable" && (
                      <AlertCircle className="w-4 h-4 text-red-500" />
                    )}
                    {!d.isCheckingDomain && d.domainStatus === "error" && (
                      <AlertCircle className="w-4 h-4 text-yellow-500" />
                    )}
                    {d.myCT?.customDomainStatus === "active" && (
                      <Check className="w-4 h-4 text-green-500" />
                    )}
                  </div>
                </div>

                {d.domainStatus === "available" && !d.myCT?.customDomainStatus && (
                  <Button
                    onClick={d.handleRequestDomain}
                    disabled={d.isRequestingDomain}
                    className="h-10 btn-primary-glow bg-primary hover:bg-primary/90 whitespace-nowrap"
                  >
                    {d.isRequestingDomain ? (
                      <Loader2 className="w-4 h-4 animate-spin" />
                    ) : (
                      "Solicitar"
                    )}
                  </Button>
                )}
              </div>

              <div className="flex flex-col gap-1">
                {d.myCT?.customDomainStatus === "pending" && (
                  <div className="flex items-center gap-2 p-2 rounded-lg bg-yellow-500/10 border border-yellow-500/20 text-yellow-500">
                    <Clock className="w-4 h-4 shrink-0" />
                    <span className="text-xs font-bold uppercase tracking-wider">
                      Solicitação pendente: nossa equipe está configurando seu domínio.
                    </span>
                  </div>
                )}
                {d.effectivePixData?.qr_code && !d.isDomainPaymentPaid && (
                  <div className="flex flex-col gap-3 p-3 rounded-xl bg-blue-500/10 border border-blue-500/20 text-blue-100">
                    <div className="flex items-start justify-between gap-3">
                      <div className="space-y-1">
                        <p className="text-xs font-bold uppercase tracking-wider text-blue-300">
                          Pagamento registrado
                        </p>
                        <p className="text-xs text-muted-foreground">
                          O QR Code Pix já foi gerado para {d.customDomain || d.myCT?.customDomain}.
                          A confirmação acontece em tempo real.
                        </p>
                      </div>
                      <QrCode className="w-4 h-4 text-blue-400 shrink-0 mt-0.5" />
                    </div>
                    <div className="flex items-center gap-2">
                      <Button
                        type="button"
                        size="sm"
                        onClick={() => d.setShowPaymentModal(true)}
                        className="bg-blue-600 hover:bg-blue-700"
                      >
                        Ver QR Code
                      </Button>
                      <span className="text-[10px] text-blue-200">
                        Status atual: {d.paymentStatusLabel}
                      </span>
                    </div>
                  </div>
                )}
                {d.isDomainPaymentPaid && d.myCT?.customDomainStatus !== "active" && (
                  <div className="flex items-center gap-2 p-3 rounded-xl bg-green-500/10 border border-green-500/20 text-green-100">
                    <CheckCircle2 className="w-4 h-4 shrink-0 text-green-500" />
                    <span className="text-xs font-bold uppercase tracking-wider">
                      Pagamento confirmado! Sua assinatura foi registrada e a equipe pode seguir com
                      a ativação.
                    </span>
                  </div>
                )}
                {d.myCT?.customDomainStatus === "active" && (
                  <div className="flex items-center gap-2 p-2 rounded-lg bg-green-500/10 border border-green-500/20 text-green-500">
                    <Check className="w-4 h-4 shrink-0" />
                    <span className="text-xs font-bold uppercase tracking-wider">
                      Domínio ativo e configurado!
                    </span>
                  </div>
                )}
                {d.domainStatus === "available" && !d.myCT?.customDomainStatus && (
                  <p className="text-[10px] text-green-500 font-medium">
                    Este domínio está disponível! Clique em solicitar para iniciar o processo.
                  </p>
                )}
                {d.domainStatus === "unavailable" && !d.myCT?.customDomainStatus && (
                  <p className="text-[10px] text-red-500 font-medium">
                    Este domínio já está registrado ou é inválido.
                  </p>
                )}
                <p className="text-[10px] text-muted-foreground">
                  Não se preocupe com a parte técnica. Basta escolher um domínio disponível e
                  solicitar — nossa equipe cuida do apontamento DNS e da ativação.
                </p>
              </div>
            </div>
          </CardContent>
        </Card>
      </div>
    </>
  );
}
