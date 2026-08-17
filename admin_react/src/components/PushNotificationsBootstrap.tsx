import { useEffect, useRef } from "react";
import { useMutation } from "convex/react";
import { useLocation } from "wouter";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { ToastAction } from "@/components/ui/toast";
import { initializePushNotifications, isPushSupportedOnDevice } from "@/lib/push-notifications";
import {
  parsePushNotificationData,
  requestPaymentApproval,
} from "@/lib/notification-payment-approval";

export function PushNotificationsBootstrap() {
  const { user, token } = useAuth();
  const [, setLocation] = useLocation();
  const { toast } = useToast();
  const registerDeviceToken = useMutation(api.pushNotifications.registerDeviceToken);
  const hasInitializedRef = useRef(false);

  useEffect(() => {
    if (!isPushSupportedOnDevice()) return;
    if (!token || !user) return;
    if (!["admin", "user", "instructor"].includes(user.role)) return;
    if (hasInitializedRef.current) return;

    let cancelled = false;

    const timer = window.setTimeout(() => {
      if (cancelled || hasInitializedRef.current) return;

      hasInitializedRef.current = true;

      void initializePushNotifications({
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
        onRegistrationError: (message) => {
          console.error("[Push] registrationError:", message);
        },
      }).catch((error) => {
        console.error("[Push] Falha ao inicializar:", error);
        hasInitializedRef.current = false;
      });
    }, 3000);

    return () => {
      cancelled = true;
      window.clearTimeout(timer);
    };
  }, [registerDeviceToken, setLocation, toast, token, user?.role]);

  useEffect(() => {
    if (!token || user?.role !== "admin") {
      hasInitializedRef.current = false;
    }
  }, [token, user?.role]);

  return null;
}
