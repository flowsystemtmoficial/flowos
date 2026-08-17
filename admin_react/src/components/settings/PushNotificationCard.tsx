import { useCallback, useEffect, useState } from "react";
import { useMutation } from "convex/react";
import { useLocation } from "wouter";
import { Bell, BellOff } from "lucide-react";
import { api } from "@convex/_generated/api";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import {
  getPushPermissionStatus,
  initializePushNotifications,
  isPushSupportedOnDevice,
  type PushPermissionStatus,
} from "@/lib/push-notifications";
import {
  parsePushNotificationData,
  requestPaymentApproval,
} from "@/lib/notification-payment-approval";
import { ToastAction } from "@/components/ui/toast";
import { isNativeApp } from "@/lib/platform";
import { cn } from "@/lib/utils";

const profileCardClass = "border-card-border bg-card/50 backdrop-blur-sm shadow-sm";

function getStatusLabel(status: PushPermissionStatus): string {
  switch (status) {
    case "granted":
      return "Ativadas";
    case "denied":
      return "Bloqueadas";
    case "prompt":
      return "Desativadas";
    default:
      return "Não disponível neste dispositivo";
  }
}

export function PushNotificationCard() {
  const { token, user } = useAuth();
  const { toast } = useToast();
  const [, setLocation] = useLocation();
  const registerDeviceToken = useMutation(api.pushNotifications.registerDeviceToken);
  const nativePush = isPushSupportedOnDevice();
  const canUseNativePush = !!token && !!user;

  const [pushStatus, setPushStatus] = useState<PushPermissionStatus>(() => {
    if (nativePush) return "prompt";
    if (typeof Notification !== "undefined") {
      return Notification.permission === "granted"
        ? "granted"
        : Notification.permission === "denied"
          ? "denied"
          : "prompt";
    }
    return "unsupported";
  });
  const [isActivating, setIsActivating] = useState(false);

  const refreshStatus = useCallback(async () => {
    if (nativePush) {
      setPushStatus(await getPushPermissionStatus());
      return;
    }

    if (typeof Notification !== "undefined") {
      setPushStatus(
        Notification.permission === "granted"
          ? "granted"
          : Notification.permission === "denied"
            ? "denied"
            : "prompt",
      );
    }
  }, [nativePush]);

  useEffect(() => {
    void refreshStatus();
  }, [refreshStatus]);

  const requestPushPermission = async () => {
    if (nativePush) {
      if (!token || !user) {
        toast({
          variant: "destructive",
          title: "Login necessário",
          description: "Entre na sua conta para ativar notificações no app.",
        });
        return;
      }

      setIsActivating(true);
      try {
        const status = await initializePushNotifications({
          sessionToken: token,
          registerDeviceToken,
          onNavigate: (path) => setLocation(path),
          onForegroundNotification: ({ title, body, data }) => {
            const parsed = parsePushNotificationData(data);
            const canApprove =
              parsed.actionId === "approve_payment" && parsed.studentId && parsed.approvalType;

            toast({
              title,
              description: body,
              ...(canApprove
                ? {
                    action: (
                      <ToastAction
                        altText="Aprovar pagamento"
                        onClick={() => {
                          requestPaymentApproval({
                            studentId: parsed.studentId!,
                            approvalType: parsed.approvalType!,
                          });
                        }}
                      >
                        Aprovar pagamento
                      </ToastAction>
                    ),
                  }
                : {}),
            });
          },
        });
        setPushStatus(status);

        if (status === "granted") {
          const roleMessages: Record<string, string> = {
            admin: "Você receberá alertas de matrículas e pagamentos neste celular.",
            user: "Você receberá lembretes de mensalidades e eventos neste celular.",
            instructor: "Você receberá alertas de turmas e horários neste celular.",
          };
          toast({
            title: "Notificações ativadas!",
            description: roleMessages[user?.role ?? "user"] ?? roleMessages.user,
          });
        } else if (status === "denied") {
          toast({
            variant: "destructive",
            title: "Permissão negada",
            description: "Abra as configurações do Android e permita notificações para o FitFlow.",
          });
        }
      } catch (error) {
        toast({
          variant: "destructive",
          title: "Erro ao ativar",
          description: error instanceof Error ? error.message : "Tente novamente em instantes.",
        });
      } finally {
        setIsActivating(false);
      }
      return;
    }

    if (!("Notification" in window)) {
      toast({
        variant: "destructive",
        title: "Não suportado",
        description: "Seu navegador não suporta notificações push.",
      });
      return;
    }

    const permission = await Notification.requestPermission();
    setPushStatus(
      permission === "granted" ? "granted" : permission === "denied" ? "denied" : "prompt",
    );

    if (permission === "granted") {
      toast({
        title: "Notificações ativadas!",
        description: "Você receberá atualizações importantes aqui.",
      });
    }
  };

  const description = nativePush
    ? "Receba alertas nativos no celular sobre matrículas, mensalidades, turmas e eventos."
    : "Receba alertas em tempo real diretamente no seu navegador.";

  return (
    <Card className={profileCardClass}>
      <CardHeader className="pb-3">
        <CardTitle className="text-sm font-bold text-foreground flex items-center gap-2">
          <div className="p-1.5 rounded-lg bg-orange-500/10 border border-orange-500/20">
            <Bell className="w-3.5 h-3.5 text-orange-500" />
          </div>
          Notificações Push
        </CardTitle>
        <CardDescription className="text-xs text-muted-foreground">{description}</CardDescription>
      </CardHeader>
      <CardContent className="space-y-4">
        <div className="flex items-center justify-between">
          <div className="flex flex-col gap-0.5">
            <span className="text-sm font-medium text-foreground">
              {isNativeApp() ? "Permissão do app" : "Permissão do navegador"}
            </span>
            <span className="text-xs text-muted-foreground">{getStatusLabel(pushStatus)}</span>
          </div>
          <Button
            variant="outline"
            size="sm"
            onClick={requestPushPermission}
            disabled={
              pushStatus === "granted" ||
              pushStatus === "denied" ||
              pushStatus === "unsupported" ||
              isActivating ||
              (nativePush && !canUseNativePush)
            }
            className={cn(
              "h-8 text-xs",
              pushStatus === "granted"
                ? "border-green-500/50 text-green-500"
                : "border-card-border",
            )}
          >
            {pushStatus === "granted" ? (
              <Bell className="w-3 h-3 mr-1" />
            ) : (
              <BellOff className="w-3 h-3 mr-1" />
            )}
            {isActivating ? "Ativando..." : pushStatus === "granted" ? "Ativas" : "Ativar"}
          </Button>
        </div>
      </CardContent>
    </Card>
  );
}
