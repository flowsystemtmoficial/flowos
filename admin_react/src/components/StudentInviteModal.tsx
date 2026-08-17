import { useState } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogFooter,
  DialogDescription,
} from "@/components/ui/dialog";
import { useToast } from "@/hooks/use-toast";
import { Copy, Check, Link as LinkIcon } from "lucide-react";
import { getPublicRegistrationPath } from "@/lib/ct-domain";

interface StudentInviteModalProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
}

export function StudentInviteModal({ open, onOpenChange }: StudentInviteModalProps) {
  const { toast } = useToast();

  const [inviteLink, setInviteLink] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);

  const handleGenerate = () => {
    const baseUrl = window.location.origin;
    const link = `${baseUrl}${getPublicRegistrationPath()}`;
    setInviteLink(link);

    toast({
      title: "Link gerado",
      description: "O link de cadastro foi gerado com sucesso.",
    });
  };

  const handleCopy = () => {
    if (inviteLink) {
      navigator.clipboard.writeText(inviteLink);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
      toast({
        title: "Link copiado",
        description: "O link foi copiado para a área de transferência.",
      });
    }
  };

  const resetAndClose = () => {
    setInviteLink(null);
    setCopied(false);
    onOpenChange(false);
  };

  return (
    <Dialog open={open} onOpenChange={resetAndClose}>
      <DialogContent className="w-[95%] sm:max-w-[450px] max-h-[95vh] overflow-y-auto p-4 sm:p-6">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2">
            <LinkIcon className="w-5 h-5 text-primary" />
            Link de Cadastro de Aluno
          </DialogTitle>
          <DialogDescription>
            Gere um link para compartilhar com seus alunos. Qualquer pessoa com este link pode se
            cadastrar na sua academia.
          </DialogDescription>
        </DialogHeader>

        {!inviteLink ? (
          <div className="grid gap-4 py-4">
            <div className="p-4 bg-muted/50 rounded-lg border border-dashed border-border text-center">
              <p className="text-sm text-muted-foreground">
                Clique no botão abaixo para gerar o link de cadastro para seus alunos.
              </p>
            </div>
          </div>
        ) : (
          <div className="grid gap-4 py-4">
            <div className="p-4 bg-muted rounded-lg border border-dashed border-primary/50">
              <p className="text-sm font-medium mb-2">Link de Cadastro:</p>
              <div className="flex gap-2">
                <Input value={inviteLink} readOnly className="bg-background" />
                <Button size="icon" variant="outline" onClick={handleCopy}>
                  {copied ? (
                    <Check className="w-4 h-4 text-green-500" />
                  ) : (
                    <Copy className="w-4 h-4" />
                  )}
                </Button>
              </div>
              <p className="text-xs text-muted-foreground mt-2">
                Este link identifica sua academia automaticamente pelo domínio.
              </p>
            </div>
          </div>
        )}

        <DialogFooter>
          {!inviteLink ? (
            <>
              <Button variant="outline" onClick={() => onOpenChange(false)}>
                Cancelar
              </Button>
              <Button onClick={handleGenerate} className="bg-orange-500 hover:bg-orange-600">
                Gerar Link
              </Button>
            </>
          ) : (
            <Button variant="outline" onClick={resetAndClose} className="w-full">
              Fechar
            </Button>
          )}
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
