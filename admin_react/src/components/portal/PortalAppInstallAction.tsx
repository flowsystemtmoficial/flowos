import { useCallback, useEffect, useMemo, useState, type ReactNode } from "react";
import { Share, Smartphone } from "lucide-react";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import type { PortalAction } from "@/components/portal/PortalActionList";
import { usePWAInstall } from "@/hooks/use-pwa-install";
import { isNativeApp, isPwaInstalled } from "@/lib/platform";

function isIosDevice(): boolean {
  if (typeof navigator === "undefined") return false;
  return /iphone|ipad|ipod/i.test(navigator.userAgent);
}

function isIosSafari(): boolean {
  if (!isIosDevice()) return false;
  const ua = navigator.userAgent;
  return /Safari/i.test(ua) && !/CriOS|FxiOS|EdgiOS|OPiOS|Instagram|FBAN|FBAV/i.test(ua);
}

export function usePortalAppInstallAction(): {
  action: PortalAction | null;
  installDialog: ReactNode;
} {
  const { isInstallable, handleInstall } = usePWAInstall();
  const [alreadyInstalled, setAlreadyInstalled] = useState(false);
  const [helpOpen, setHelpOpen] = useState(false);

  useEffect(() => {
    setAlreadyInstalled(isPwaInstalled());
  }, []);

  const handleClick = useCallback(async () => {
    if (isInstallable) {
      await handleInstall();
      return;
    }

    // iOS não tem beforeinstallprompt — o máximo possível é abrir o menu Compartilhar.
    if (isIosDevice() && typeof navigator.share === "function") {
      try {
        await navigator.share({
          title: document.title,
          url: window.location.href,
          text: "Adicione à Tela de Início para acessar o app da academia.",
        });
        return;
      } catch (error) {
        if (error instanceof DOMException && error.name === "AbortError") {
          return;
        }
      }
    }

    setHelpOpen(true);
  }, [isInstallable, handleInstall]);

  const action = useMemo((): PortalAction | null => {
    if (alreadyInstalled || isNativeApp()) return null;

    return {
      id: "install-app",
      icon: Smartphone,
      title: "Baixar aplicativo",
      description: isIosDevice()
        ? "Abre o menu do iPhone — toque em Adicionar à Tela de Início."
        : "Instale no celular para acesso rápido ao Unidade.",
      onClick: () => {
        void handleClick();
      },
    };
  }, [alreadyInstalled, handleClick]);

  const installDialog = (
    <Dialog open={helpOpen} onOpenChange={setHelpOpen}>
      <DialogContent className="max-w-sm border-white/10 bg-card/95 backdrop-blur-md">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2 text-lg">
            <Smartphone className="h-5 w-5 text-primary" />
            Instalar aplicativo
          </DialogTitle>
          <DialogDescription className="text-left text-sm leading-relaxed">
            {isIosDevice()
              ? "No iPhone, a Apple não permite instalar com um toque automático. Use o Safari e siga:"
              : "Para instalar no celular, siga os passos abaixo. No computador, procure a opção de instalar no menu do navegador (ícone na barra de endereço)."}
          </DialogDescription>
        </DialogHeader>
        {isIosDevice() && !isIosSafari() && (
          <p className="rounded-lg border border-amber-500/30 bg-amber-500/10 px-3 py-2 text-xs leading-relaxed text-amber-200/90">
            Para instalar, abra este link no <strong>Safari</strong> (toque nos três pontos do
            Instagram/WhatsApp e escolha &quot;Abrir no Safari&quot;).
          </p>
        )}
        <ol className="space-y-3 text-sm text-foreground">
          {isIosDevice() ? (
            <>
              <li className="flex gap-3">
                <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-primary/15 text-xs font-bold text-primary">
                  1
                </span>
                <span>
                  Toque em <strong>Baixar aplicativo</strong> de novo para abrir o menu{" "}
                  <strong>Compartilhar</strong>{" "}
                  <Share className="inline h-4 w-4 align-text-bottom opacity-80" /> (se não abriu).
                </span>
              </li>
              <li className="flex gap-3">
                <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-primary/15 text-xs font-bold text-primary">
                  2
                </span>
                <span>
                  Role o menu e toque em <strong>Adicionar à Tela de Início</strong>.
                </span>
              </li>
              <li className="flex gap-3">
                <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-primary/15 text-xs font-bold text-primary">
                  3
                </span>
                <span>
                  Confirme em <strong>Adicionar</strong>. O ícone da academia ficará na tela
                  inicial.
                </span>
              </li>
            </>
          ) : (
            <>
              <li className="flex gap-3">
                <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-primary/15 text-xs font-bold text-primary">
                  1
                </span>
                <span>
                  Toque em <strong>Compartilhar</strong>{" "}
                  <Share className="inline h-4 w-4 align-text-bottom opacity-80" /> na barra do
                  navegador.
                </span>
              </li>
              <li className="flex gap-3">
                <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-primary/15 text-xs font-bold text-primary">
                  2
                </span>
                <span>
                  Escolha <strong>Adicionar à Tela de Início</strong> (ou &quot;Instalar app&quot;
                  no Android).
                </span>
              </li>
              <li className="flex gap-3">
                <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-primary/15 text-xs font-bold text-primary">
                  3
                </span>
                <span>
                  Confirme em <strong>Adicionar</strong>. O ícone da academia aparecerá na sua tela
                  inicial.
                </span>
              </li>
            </>
          )}
        </ol>
        <Button type="button" className="w-full" onClick={() => setHelpOpen(false)}>
          Entendi
        </Button>
      </DialogContent>
    </Dialog>
  );

  return { action, installDialog };
}
