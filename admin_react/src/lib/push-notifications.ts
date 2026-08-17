import {
  PushNotifications,
  type ActionPerformed,
  type PushNotificationSchema,
  type RegistrationError,
  type Token,
} from "@capacitor/push-notifications";
import { Capacitor } from "@capacitor/core";
import { getNativePlatform, isNativeApp } from "@/lib/platform";
import {
  parsePushNotificationData,
  requestPaymentApproval,
  type PaymentApprovalType,
} from "@/lib/notification-payment-approval";

export type PushPermissionStatus = "granted" | "denied" | "prompt" | "unsupported";

export type PushNotificationActionPayload = {
  actionId: string;
  studentId?: string;
  approvalType?: PaymentApprovalType;
  link?: string;
};

type ForegroundNotificationPayload = {
  title: string;
  body: string;
  data?: Record<string, unknown>;
};

type PushListeners = {
  onNavigate: (path: string) => void;
  onForegroundNotification?: (payload: ForegroundNotificationPayload) => void;
  onNotificationAction?: (payload: PushNotificationActionPayload) => void;
  onRegistrationError?: (message: string) => void;
};

let listenersAttached = false;
let lastSessionToken: string | null = null;
let registerDeviceTokenFn:
  | ((args: {
      token: string;
      deviceToken: string;
      platform: "android" | "ios";
    }) => Promise<unknown>)
  | null = null;

function handleNotificationAction(
  actionId: string,
  data: Record<string, unknown> | undefined,
  listeners: PushListeners,
) {
  const parsed = parsePushNotificationData(data);

  if (actionId === "approve_payment" && parsed.studentId && parsed.approvalType) {
    listeners.onNotificationAction?.({
      actionId,
      studentId: parsed.studentId,
      approvalType: parsed.approvalType,
      link: parsed.link,
    });
    requestPaymentApproval({
      studentId: parsed.studentId,
      approvalType: parsed.approvalType,
    });
    return;
  }

  if (typeof parsed.link === "string" && parsed.link.length > 0) {
    listeners.onNavigate(parsed.link);
  }
}

function handlePushActionPerformed(action: ActionPerformed, listeners: PushListeners) {
  const data = action.notification.data as Record<string, unknown> | undefined;
  const actionId = action.actionId || "tap";

  if (actionId === "approve_payment") {
    handleNotificationAction("approve_payment", data, listeners);
    return;
  }

  const parsed = parsePushNotificationData(data);
  if (typeof parsed.link === "string" && parsed.link.length > 0) {
    listeners.onNavigate(parsed.link);
  }
}

function attachListeners(listeners: PushListeners) {
  if (listenersAttached) return;

  void PushNotifications.addListener("registration", async (event: Token) => {
    if (!registerDeviceTokenFn || !lastSessionToken) return;

    const platform = getNativePlatform();
    if (platform !== "android" && platform !== "ios") return;

    try {
      await registerDeviceTokenFn({
        token: lastSessionToken,
        deviceToken: event.value,
        platform,
      });
    } catch (error) {
      console.error("[Push] Falha ao registrar token no servidor:", error);
    }
  });

  void PushNotifications.addListener("registrationError", (error: RegistrationError) => {
    console.error("[Push] Erro de registro FCM:", error);
    listeners.onRegistrationError?.(error.error);
  });

  void PushNotifications.addListener(
    "pushNotificationReceived",
    (notification: PushNotificationSchema) => {
      const data = notification.data as Record<string, unknown> | undefined;
      listeners.onForegroundNotification?.({
        title: notification.title ?? (typeof data?.title === "string" ? data.title : "FitFlow"),
        body: notification.body ?? (typeof data?.body === "string" ? data.body : ""),
        data,
      });
    },
  );

  void PushNotifications.addListener(
    "pushNotificationActionPerformed",
    (action: ActionPerformed) => {
      handlePushActionPerformed(action, listeners);
    },
  );

  if (typeof window !== "undefined") {
    window.addEventListener("fitflow:push-action", (event) => {
      const detail = (event as CustomEvent<Record<string, unknown>>).detail;
      const actionId = typeof detail?.actionId === "string" ? detail.actionId : "tap";
      handleNotificationAction(actionId, detail, listeners);
    });
  }

  listenersAttached = true;
}

export async function getPushPermissionStatus(): Promise<PushPermissionStatus> {
  if (!isNativeApp()) return "unsupported";

  const result = await PushNotifications.checkPermissions();
  if (result.receive === "granted") return "granted";
  if (result.receive === "denied") return "denied";
  return "prompt";
}

export async function initializePushNotifications(options: {
  sessionToken: string;
  registerDeviceToken: (args: {
    token: string;
    deviceToken: string;
    platform: "android" | "ios";
  }) => Promise<unknown>;
  onNavigate: (path: string) => void;
  onForegroundNotification?: (payload: ForegroundNotificationPayload) => void;
  onNotificationAction?: (payload: PushNotificationActionPayload) => void;
  onRegistrationError?: (message: string) => void;
}): Promise<PushPermissionStatus> {
  if (!isNativeApp()) return "unsupported";

  lastSessionToken = options.sessionToken;
  registerDeviceTokenFn = options.registerDeviceToken;
  attachListeners(options);

  const permission = await PushNotifications.requestPermissions();
  if (permission.receive !== "granted") {
    return permission.receive === "denied" ? "denied" : "prompt";
  }

  await PushNotifications.register();
  return "granted";
}

export async function unregisterPushNotifications(options: {
  sessionToken: string;
  deviceToken: string;
  unregisterDeviceToken: (args: { token: string; deviceToken: string }) => Promise<unknown>;
}): Promise<void> {
  if (!isNativeApp()) return;

  const trimmedToken = options.deviceToken.trim();
  if (trimmedToken) {
    await options.unregisterDeviceToken({
      token: options.sessionToken,
      deviceToken: trimmedToken,
    });
  }

  await PushNotifications.removeAllListeners();
  listenersAttached = false;
  lastSessionToken = null;
  registerDeviceTokenFn = null;
}

export function isPushSupportedOnDevice(): boolean {
  return isNativeApp() && Capacitor.isPluginAvailable("PushNotifications");
}
