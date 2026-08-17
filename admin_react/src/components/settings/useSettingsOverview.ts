import { useMemo } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { DEFAULT_NOTIFICATION_PREFS } from "@/components/settings/NotificationPrefsPanel";

export type DomainStatus = "active" | "pending" | "none";

export function useSettingsOverview() {
  const { user, token } = useAuth();
  const { myCT, isLoading: ctLoading } = useCt();

  const studentMe = useQuery(api.members.getMe, token ? { token } : "skip");
  const savedPrefs = useQuery(
    api.onboarding.getNotificationPrefs,
    token && user?.role === "admin" ? { token } : "skip",
  );
  const adminsData = useQuery(
    api.ctAdmins.list,
    token && user?.role === "admin" ? { token } : "skip",
  );

  return useMemo(() => {
    const isAdmin = user?.role === "admin";
    const hasFaceId = Boolean(studentMe?.member?.faceDescriptors?.length);
    const facialEnabled = Boolean(myCT?.facialAttendanceEnabled);

    let domainStatus: DomainStatus = "none";
    if (myCT?.customDomain?.trim()) {
      domainStatus = myCT.customDomainStatus === "active" ? "active" : "pending";
    } else if (myCT?.subdomain?.trim()) {
      domainStatus = "active";
    }

    const prefs = savedPrefs ?? DEFAULT_NOTIFICATION_PREFS;
    const activeNotificationChannels = isAdmin ? Object.values(prefs).filter(Boolean).length : 0;

    const roleLabel =
      user?.role === "admin"
        ? "Administrador"
        : user?.role === "instructor"
          ? "Instrutor"
          : user?.role === "user"
            ? "Aluno"
            : "Usuário";

    return {
      isLoading: (ctLoading && isAdmin) || (isAdmin && adminsData === undefined),
      user,
      myCT,
      isAdmin,
      roleLabel,
      hasFaceId,
      facialEnabled,
      domainStatus,
      activeNotificationChannels,
      adminCount: adminsData?.admins.length ?? 0,
      pendingAdminInvites: adminsData?.pendingInvitations.length ?? 0,
      memberSince: user?.createdAt ? new Date(user.createdAt).toLocaleDateString("pt-BR") : null,
    };
  }, [user, myCT, ctLoading, studentMe, savedPrefs, adminsData]);
}
