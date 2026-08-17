import { useState } from "react";
import { useConvex } from "convex/react";
import { api } from "@convex/_generated/api";
import { useToast } from "@/hooks/use-toast";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Link2, Copy, QrCode, RefreshCw } from "lucide-react";

type SharePortalDialogProps = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  myCT: {
    name?: string;
    logo?: string;
    logoUrl?: string;
    primaryColor?: string;
    subdomain?: string;
  } | null;
  rawCtLogo?: string;
  ctLogoStorageUrl?: string | null;
};

export function SharePortalDialog({
  open,
  onOpenChange,
  myCT,
  rawCtLogo,
  ctLogoStorageUrl,
}: SharePortalDialogProps) {
  const { toast } = useToast();
  const convex = useConvex();
  const [isGeneratingPoster, setIsGeneratingPoster] = useState(false);

  const handleGenerateRegistrationPdf = async (pageSize: "A4" | "A3" = "A4") => {
    setIsGeneratingPoster(true);
    try {
      const registrationUrl = `${window.location.origin}/autoatendimento`;
      const { generateStudentPortalPosterPdf, resolveCtLogoUrl } = await import("@/lib/pdf-utils");

      let storageLogoUrl = ctLogoStorageUrl ?? undefined;
      if (
        !storageLogoUrl &&
        rawCtLogo &&
        !rawCtLogo.startsWith("http") &&
        !rawCtLogo.startsWith("data:")
      ) {
        storageLogoUrl =
          (await convex.query(api.auth.getFileUrl, { storageId: rawCtLogo })) ?? undefined;
      }

      const blob = await generateStudentPortalPosterPdf({
        url: registrationUrl,
        ctName: myCT?.name ?? "Sua academia",
        logoUrl: resolveCtLogoUrl({
          logoUrl: myCT?.logoUrl,
          logo: myCT?.logo,
          storageUrl: storageLogoUrl,
        }),
        primaryColor: myCT?.primaryColor,
        pageSize,
      });

      const slug = myCT?.subdomain || "academia";
      const sizeSuffix = pageSize === "A3" ? "-a3" : "";
      const outUrl = URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = outUrl;
      a.download = `cadastro-aluno-${slug}${sizeSuffix}-${Date.now()}.pdf`;
      document.body.appendChild(a);
      a.click();
      a.remove();
      setTimeout(() => URL.revokeObjectURL(outUrl), 0);

      toast({
        title: "PDF baixado!",
        description:
          pageSize === "A3"
            ? "PDF em formato A3 gerado para impressão em placa maior."
            : "PDF em formato A4 com QR Code centralizado gerado e baixado automaticamente.",
      });
    } catch (e: unknown) {
      const message = e instanceof Error ? e.message : "Não foi possível gerar o PDF com QR Code.";
      toast({
        variant: "destructive",
        title: "Erro ao gerar PDF",
        description: message,
      });
    } finally {
      setIsGeneratingPoster(false);
    }
  };

  const handleCopyPublicInviteLink = async () => {
    const link = `${window.location.origin}/autoatendimento`;
    try {
      await navigator.clipboard.writeText(link);
      toast({ title: "Link copiado!", description: link });
    } catch {
      toast({
        variant: "destructive",
        title: "Não foi possível copiar",
        description:
          "Seu navegador bloqueou a cópia automática. Copie manualmente o link de cadastro.",
      });
    }
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="bg-card border-card-border sm:max-w-md">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2">
            <Link2 className="w-5 h-5 text-orange-500" />
            Cadastro de alunos
          </DialogTitle>
          <DialogDescription>
            Gere um PDF com QR Code do portal (cadastro, diária e mensalidade) ou copie o link
            público.
          </DialogDescription>
        </DialogHeader>
        <DialogFooter className="flex-col gap-2 sm:flex-col">
          <Button
            onClick={() => void handleGenerateRegistrationPdf("A4")}
            disabled={isGeneratingPoster}
            className="w-full btn-primary-glow"
          >
            {isGeneratingPoster ? (
              <RefreshCw className="w-4 h-4 mr-2 animate-spin" />
            ) : (
              <QrCode className="w-4 h-4 mr-2" />
            )}
            Baixar PDF A4 (QR Code)
          </Button>
          <Button
            variant="secondary"
            onClick={() => void handleGenerateRegistrationPdf("A3")}
            disabled={isGeneratingPoster}
            className="w-full"
          >
            {isGeneratingPoster ? (
              <RefreshCw className="w-4 h-4 mr-2 animate-spin" />
            ) : (
              <QrCode className="w-4 h-4 mr-2" />
            )}
            Baixar PDF A3 (placa grande)
          </Button>
          <Button
            variant="outline"
            onClick={async () => {
              onOpenChange(false);
              await handleCopyPublicInviteLink();
            }}
            className="w-full"
          >
            <Copy className="w-4 h-4 mr-2" />
            Copiar link
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
