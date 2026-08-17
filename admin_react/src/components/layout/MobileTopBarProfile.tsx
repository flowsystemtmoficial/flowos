import type { MouseEvent } from "react";
import { Link } from "wouter";
import { ArrowLeftRight } from "lucide-react";
import { useAuth } from "@/hooks/use-auth";
import { useStudentMe } from "@/hooks/use-student-me";
import { useMobileCtContext } from "@/providers/MobileCtProvider";
import { StudentAvatar } from "@/components/students/studentAvatar";
import { getTopBarSubtitle } from "@/lib/topBarDisplay";
import { SETTINGS_ROUTES } from "@/lib/settingsRoutes";
import { isNativeApp } from "@/lib/platform";
import { useCachedFileUrl } from "@/hooks/use-cached-file-url";
import { cn } from "@/lib/utils";

export function MobileTopBarProfile() {
  const { user, token, logout } = useAuth();
  const studentMe = useStudentMe(token);
  const mobileCtx = useMobileCtContext();
  const resolvedUserAvatar = useCachedFileUrl(user?.avatarUrl);

  if (!user) return null;

  const avatarUrl = studentMe?.avatarUrl ?? resolvedUserAvatar;
  const subtitle = getTopBarSubtitle(user.role, studentMe?.category ?? null);
  const showSwitchCt = isNativeApp() && mobileCtx;

  const handleSwitchCt = (event: MouseEvent) => {
    event.preventDefault();
    event.stopPropagation();
    void mobileCtx?.clearCt().then(() => logout());
  };

  return (
    <Link href={SETTINGS_ROUTES.perfil} className="flex items-center gap-3 min-w-0 flex-1">
      <StudentAvatar id={user._id} name={user.name} avatarUrl={avatarUrl} size="xs" />
      <div className="min-w-0 flex-1">
        <p className="text-sm font-bold text-foreground truncate leading-tight">{user.name}</p>
        <div className="flex items-center gap-1 min-w-0 mt-0.5">
          {showSwitchCt ? (
            <button
              type="button"
              onClick={handleSwitchCt}
              className={cn(
                "shrink-0 p-0.5 rounded-md text-muted-foreground",
                "hover:text-foreground hover:bg-accent/50 transition-colors",
              )}
              aria-label="Trocar academia"
            >
              <ArrowLeftRight className="w-3 h-3" strokeWidth={2} />
            </button>
          ) : (
            <ArrowLeftRight
              className="w-3 h-3 shrink-0 text-muted-foreground"
              strokeWidth={2}
              aria-hidden
            />
          )}
          <span className="text-xs text-muted-foreground truncate">{subtitle}</span>
        </div>
      </div>
    </Link>
  );
}
