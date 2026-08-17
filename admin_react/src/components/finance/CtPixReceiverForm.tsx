import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { Landmark } from "lucide-react";

export type CtReceiverFormValues = {
  pixCopiaECola: string;
  pixKey: string;
  pixRecipientName: string;
  pixRecipientCpf: string;
  pixBank: string;
  pixIdentifier: string;
  pixCity: string;
};

type CtPixReceiverFormProps = {
  values: CtReceiverFormValues;
  onChange: (field: keyof CtReceiverFormValues, value: string) => void;
  hasDynamicPix?: boolean;
};

export function CtPixReceiverForm({
  values,
  onChange,
  hasDynamicPix = false,
}: CtPixReceiverFormProps) {
  return (
    <div className="rounded-xl border border-card-border bg-muted/10 p-4 space-y-4">
      <div className="flex items-center gap-2">
        <Landmark className="w-4 h-4 text-orange-500" />
        <p className="text-xs font-bold uppercase tracking-wide text-muted-foreground">
          Dados do recebedor
        </p>
      </div>
      <p className="text-xs text-muted-foreground leading-relaxed">
        Com a chave Pix configurada, o copia e cola é gerado automaticamente para cada cobrança
        (incluindo descontos). Os códigos fixos por plano abaixo são opcionais e servem só como
        fallback legado.
      </p>

      <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
        <div className="space-y-2 sm:col-span-2">
          <Label htmlFor="pixKey" className="text-xs font-bold uppercase tracking-wide">
            Chave Pix {hasDynamicPix ? "" : "(principal)"}
          </Label>
          <Input
            id="pixKey"
            value={values.pixKey}
            onChange={(e) => onChange("pixKey", e.target.value)}
            placeholder="E-mail, CPF, telefone ou chave aleatória"
            className="bg-background border-card-border"
          />
          {!values.pixKey.trim() && (
            <p className="text-[11px] text-amber-500/90">
              Sem chave Pix, será necessário colar um código fixo em cada plano.
            </p>
          )}
        </div>
        <div className="space-y-2">
          <Label htmlFor="pixIdentifier" className="text-xs font-bold uppercase tracking-wide">
            Identificador
          </Label>
          <Input
            id="pixIdentifier"
            value={values.pixIdentifier}
            onChange={(e) => onChange("pixIdentifier", e.target.value)}
            placeholder="Ex.: UQed0Vp7NE"
            className="bg-background border-card-border"
          />
        </div>
        <div className="space-y-2">
          <Label htmlFor="pixCity" className="text-xs font-bold uppercase tracking-wide">
            Cidade (QR)
          </Label>
          <Input
            id="pixCity"
            value={values.pixCity}
            onChange={(e) => onChange("pixCity", e.target.value)}
            placeholder="Ex.: São Paulo (máx. 15)"
            maxLength={15}
            className="bg-background border-card-border"
          />
        </div>
        <div className="space-y-2 sm:col-span-2">
          <Label htmlFor="pixRecipientName" className="text-xs font-bold uppercase tracking-wide">
            Nome do recebedor
          </Label>
          <Input
            id="pixRecipientName"
            value={values.pixRecipientName}
            onChange={(e) => onChange("pixRecipientName", e.target.value)}
            placeholder="Nome completo"
            className="bg-background border-card-border"
          />
        </div>
        <div className="space-y-2">
          <Label htmlFor="pixRecipientCpf" className="text-xs font-bold uppercase tracking-wide">
            CPF (exibição)
          </Label>
          <Input
            id="pixRecipientCpf"
            value={values.pixRecipientCpf}
            onChange={(e) => onChange("pixRecipientCpf", e.target.value)}
            placeholder="Ex.: ***612.353-**"
            className="bg-background border-card-border"
          />
        </div>
        <div className="space-y-2">
          <Label htmlFor="pixBank" className="text-xs font-bold uppercase tracking-wide">
            Banco
          </Label>
          <Input
            id="pixBank"
            value={values.pixBank}
            onChange={(e) => onChange("pixBank", e.target.value)}
            placeholder="Ex.: 260 - Nu Pagamentos S.A."
            className="bg-background border-card-border"
          />
        </div>
      </div>

      <div className="space-y-2 pt-1 border-t border-card-border/60">
        <Label
          htmlFor="pixCopiaEColaFallback"
          className="text-xs font-bold uppercase tracking-wide"
        >
          Pix padrão (fallback legado)
        </Label>
        <Textarea
          id="pixCopiaEColaFallback"
          value={values.pixCopiaECola}
          onChange={(e) => onChange("pixCopiaECola", e.target.value)}
          placeholder="Opcional — só se não usar chave Pix dinâmica"
          className="bg-background border-card-border font-mono text-xs min-h-[64px]"
        />
      </div>
    </div>
  );
}

export const emptyCtReceiverFormValues = (): CtReceiverFormValues => ({
  pixCopiaECola: "",
  pixKey: "",
  pixRecipientName: "",
  pixRecipientCpf: "",
  pixBank: "",
  pixIdentifier: "",
  pixCity: "",
});
