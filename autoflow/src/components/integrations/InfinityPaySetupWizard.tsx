import { useEffect, useState } from "react";
import { useAction, useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import {
  ArrowLeft,
  ArrowRight,
  CheckCircle2,
  ExternalLink,
  Loader2,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { useToast } from "@/hooks/use-toast";
import { useAuth } from "@/hooks/use-auth";
import { cn } from "@/lib/utils";
import {
  INFINITYPAY_DOCS_URL,
  INFINITYPAY_MIN_PRICE_REAIS,
  INFINITYPAY_SETUP_STEPS,
  INFINITYPAY_SIGNUP_URL,
} from "@/lib/infinityPayConstants";
import { IntegrationStepper } from "./IntegrationStepper";

const inputClass =
  "h-10 bg-card border-card-border text-foreground placeholder:text-muted-foreground focus-visible:ring-primary/30";

const LAST_STEP_IDX = INFINITYPAY_SETUP_STEPS.length - 1;

export function InfinityPaySetupWizard() {
  const { token } = useAuth();
  const { toast } = useToast();

  const infinityPayAccount = useQuery(
    api.infinityPay.getMyAccount,
    token ? { token } : "skip",
  );
  const upsertInfinityPayAccount = useMutation(api.infinityPay.upsertMyAccount);
  const verifyInfinityPayHandle = useAction(api.infinityPay.verifyHandle);

  const [stepIdx, setStepIdx] = useState(0);
  const [handle, setHandle] = useState("");
  const [handleSaved, setHandleSaved] = useState(false);
  const [saving, setSaving] = useState(false);
  const [initialized, setInitialized] = useState(false);

  useEffect(() => {
    if (infinityPayAccount === undefined || initialized) return;

    if (infinityPayAccount) {
      setHandle(infinityPayAccount.handle);
      setHandleSaved(true);
      setStepIdx(LAST_STEP_IDX);
    }
    setInitialized(true);
  }, [infinityPayAccount, initialized]);

  useEffect(() => {
    if (infinityPayAccount?.handle) {
      setHandle(infinityPayAccount.handle);
    }
  }, [infinityPayAccount?.handle]);

  const saveHandle = async () => {
    if (!token || !handle.trim()) return;

    setSaving(true);
    try {
      await verifyInfinityPayHandle({ token, handle: handle.trim() });
      await upsertInfinityPayAccount({ token, handle: handle.trim() });
      setHandleSaved(true);
      toast({
        title: "InfinityPay conectado",
        description: "Handle validado e salvo com sucesso.",
      });
      setStepIdx(LAST_STEP_IDX);
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao conectar InfinityPay",
        description: error instanceof Error ? error.message : "Tente novamente",
      });
    } finally {
      setSaving(false);
    }
  };

  const goNext = () => {
    if (stepIdx < LAST_STEP_IDX) {
      setStepIdx((prev) => prev + 1);
    }
  };

  const goBack = () => {
    if (stepIdx > 0) {
      setStepIdx((prev) => prev - 1);
    }
  };

  const connectedHandle = infinityPayAccount?.handle ?? (handleSaved ? handle : null);

  return (
    <div className="space-y-8">
      <IntegrationStepper
        stepIdx={stepIdx}
        completedThrough={handleSaved ? LAST_STEP_IDX : stepIdx - 1}
        onStepClick={(idx) => {
          if (idx === LAST_STEP_IDX && !handleSaved) return;
          setStepIdx(idx);
        }}
        canJumpToStep={(idx) => idx <= stepIdx || (idx === LAST_STEP_IDX && handleSaved)}
      />

      <div className="rounded-xl border border-card-border bg-muted/10 p-4 sm:p-6 min-h-[280px] flex flex-col">
        {stepIdx === 0 && (
          <div className="space-y-4 flex-1">
            <div>
              <h2 className="text-lg font-bold text-foreground">Crie sua conta InfinityPay</h2>
              <p className="text-sm text-muted-foreground mt-2">
                Cada negócio conecta a própria conta InfinityPay. O Pix das parcelas cai 100% na
                conta.
              </p>
            </div>
            <Button asChild className="h-10 btn-primary-glow bg-primary hover:bg-primary/90">
              <a href={INFINITYPAY_SIGNUP_URL} target="_blank" rel="noopener noreferrer">
                Abrir cadastro InfinityPay
                <ExternalLink className="w-4 h-4 ml-2" />
              </a>
            </Button>
          </div>
        )}

        {stepIdx === 1 && (
          <div className="space-y-4 flex-1">
            <div>
              <h2 className="text-lg font-bold text-foreground">Cadastre uma chave Pix</h2>
              <p className="text-sm text-muted-foreground mt-2">
                No app InfinityPay, vá em Configurações → Pix e cadastre uma chave (CPF, e-mail ou
                telefone). Sem isso o checkout não gera o QR Code Pix.
              </p>
            </div>
            <p className="text-sm text-amber-600/90 dark:text-amber-400/90 rounded-lg border border-amber-500/20 bg-amber-500/10 p-3">
              Se o checkout mostrar &quot;cadastre uma Chave Pix&quot;, volte ao app InfinityPay e
              conclua esse cadastro antes de testar uma cobrança.
            </p>

            <div className="rounded-lg border border-card-border bg-muted/20 p-4 space-y-2">
              <p className="text-sm font-medium text-foreground">
                Desative o endereço no checkout (recomendado para parcelas)
              </p>
              <p className="text-sm text-muted-foreground">
                Cobranças de parcela não precisam de entrega. No app InfinityPay:
              </p>
              <ol className="text-sm text-muted-foreground list-decimal list-inside space-y-1">
                <li>Toque em <span className="font-medium text-foreground">Vendas</span></li>
                <li>Abra <span className="font-medium text-foreground">Checkout</span></li>
                <li>Entre em <span className="font-medium text-foreground">Configurações</span></li>
                <li>Desative a opção de <span className="font-medium text-foreground">endereço</span></li>
              </ol>
            </div>
          </div>
        )}

        {stepIdx === 2 && (
          <div className="space-y-4 flex-1">
            <div>
              <h2 className="text-lg font-bold text-foreground">Conecte sua InfiniteTag</h2>
              <p className="text-sm text-muted-foreground mt-2">
                No app InfinityPay, copie sua InfiniteTag em Configurações (sem o{" "}
                <span className="font-mono">$</span>) e cole abaixo. 
              </p>
            </div>
            <div className="grid gap-2 max-w-md">
              <Label htmlFor="infinityPayHandle" className="text-muted-foreground">
                InfiniteTag (handle)
              </Label>
              <Input
                id="infinityPayHandle"
                value={handle}
                onChange={(e) => {
                  setHandle(e.target.value);
                  setHandleSaved(false);
                }}
                className={inputClass}
                placeholder="sua_infinite_tag"
              />
            </div>
            <Button
              type="button"
              disabled={!token || saving || !handle.trim()}
              onClick={() => void saveHandle()}
              className="h-10 btn-primary-glow bg-primary hover:bg-primary/90"
            >
              {saving ? <Loader2 className="w-4 h-4 animate-spin mr-2" /> : null}
              Validar e salvar
            </Button>
          </div>
        )}

        {stepIdx === 3 && (
          <div className="space-y-4 flex-1">
            <div className="flex items-start gap-3">
              <CheckCircle2 className="w-6 h-6 text-primary shrink-0 mt-0.5" />
              <div>
                <h2 className="text-lg font-bold text-foreground">InfinityPay conectado</h2>
                {connectedHandle ? (
                  <p className="text-sm text-muted-foreground mt-2">
                    Conta conectada como{" "}
                    <span className="font-medium text-foreground">@{connectedHandle}</span>.
                  </p>
                ) : null}
              </div>
            </div>
            <p className="text-sm text-muted-foreground">
              Para confirmar o fluxo completo, abra uma venda com parcelas, gere um Pix de teste
              (mínimo R$ {INFINITYPAY_MIN_PRICE_REAIS.toFixed(2).replace(".", ",")}) e conclua o
              pagamento no checkout.
            </p>
            <Button
              type="button"
              variant="outline"
              className={cn("h-10 border-card-border w-fit")}
              onClick={() => setStepIdx(2)}
            >
              Alterar InfiniteTag
            </Button>
          </div>
        )}

        {stepIdx < LAST_STEP_IDX && (
          <div
            className={cn(
              "flex flex-col-reverse sm:flex-row gap-3 mt-8 pt-4 border-t border-card-border",
              stepIdx === 0 ? "sm:justify-end" : "sm:justify-between",
            )}
          >
            {stepIdx > 0 ? (
              <Button
                type="button"
                variant="ghost"
                className="h-10"
                onClick={goBack}
              >
                <ArrowLeft className="w-4 h-4 mr-2" />
                Anterior
              </Button>
            ) : null}

            {stepIdx === 2 ? (
              <Button
                type="button"
                variant="outline"
                className="h-10 border-card-border"
                disabled={!handleSaved}
                onClick={goNext}
              >
                Próximo
                <ArrowRight className="w-4 h-4 ml-2" />
              </Button>
            ) : (
              <Button
                type="button"
                className="h-10 btn-primary-glow bg-primary hover:bg-primary/90"
                onClick={goNext}
              >
                {stepIdx === 0 ? "Já criei minha conta" : "Já cadastrei minha chave"}
                <ArrowRight className="w-4 h-4 ml-2" />
              </Button>
            )}
          </div>
        )}
      </div>
    </div>
  );
}
