import { Copy, Loader2, Share2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Checkbox } from "@/components/ui/checkbox";
import { Label } from "@/components/ui/label";

interface ChatShareWidgetProps {
  inviteLink: string;
  shareAck: boolean;
  onShareAckChange: (checked: boolean) => void;
  onConfirm: () => void;
  onCopied: () => void;
  busy?: boolean;
}

export function ChatShareWidget({
  inviteLink,
  shareAck,
  onShareAckChange,
  onConfirm,
  onCopied,
  busy,
}: ChatShareWidgetProps) {
  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(inviteLink);
      onCopied();
    } catch {
      /* clipboard pode falhar */
    }
  };

  const handleWhatsApp = () => {
    const text = `Olá! Faça seu cadastro na academia por aqui: ${inviteLink}`;
    window.open(`https://wa.me/?text=${encodeURIComponent(text)}`, "_blank");
  };

  return (
    <div className="space-y-3">
      <div className="rounded-xl border border-white/10 bg-black/20 p-3">
        <p className="text-xs text-muted-foreground break-all font-mono">{inviteLink}</p>
      </div>
      <div className="flex flex-wrap gap-2">
        <Button
          type="button"
          variant="outline"
          size="sm"
          className="rounded-full"
          onClick={handleCopy}
        >
          <Copy className="mr-1.5 h-3.5 w-3.5" />
          Copiar
        </Button>
        <Button
          type="button"
          variant="outline"
          size="sm"
          className="rounded-full"
          onClick={handleWhatsApp}
        >
          <Share2 className="mr-1.5 h-3.5 w-3.5" />
          WhatsApp
        </Button>
      </div>
      <div className="flex items-start gap-2 rounded-xl border border-white/8 p-3">
        <Checkbox
          id="share-ack"
          checked={shareAck}
          onCheckedChange={(v) => onShareAckChange(!!v)}
        />
        <Label htmlFor="share-ack" className="text-xs leading-relaxed cursor-pointer">
          Entendi, vou compartilhar o link com meus alunos
        </Label>
      </div>
      <Button
        type="button"
        onClick={onConfirm}
        disabled={busy || !shareAck}
        className="w-full rounded-full bg-orange-500 hover:bg-orange-600"
      >
        {busy ? <Loader2 className="h-4 w-4 animate-spin" /> : "Concluir configuração"}
      </Button>
    </div>
  );
}
