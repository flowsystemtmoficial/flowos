import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useCt } from "@/hooks/use-ct-context";
import { useAuth } from "@/hooks/use-auth";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import {
  Tooltip,
  TooltipContent,
  TooltipTrigger,
} from "@/components/ui/tooltip";
import { cn } from "@/lib/utils";

interface SidebarCtBrandProps {
  isCollapsed?: boolean;
  isMobile?: boolean;
}

export function SidebarCtBrand({ isCollapsed, isMobile }: SidebarCtBrandProps) {
  const { myCT } = useCt();
  const { token } = useAuth();

  const logoUrl = useQuery(
    api.files.getUrl,
    myCT?.logo && !myCT.logo.startsWith("http") && token
      ? { token, storageId: myCT.logo }
      : "skip",
  );

  const avatarSrc = myCT?.logo
    ? myCT.logo.startsWith("http")
      ? myCT.logo
      : logoUrl || ""
    : "";

  const ctInitials = myCT?.name
    ? myCT.name
        .split(" ")
        .slice(0, 2)
        .map((n) => n[0])
        .join("")
        .toUpperCase()
    : "CT";

  const logo = (
    <Avatar
      className={cn(
        "border border-border shrink-0",
        isCollapsed && !isMobile ? "w-11 h-11" : "w-8 h-8",
      )}
    >
      <AvatarImage src={avatarSrc} alt={myCT?.name} className="object-cover" />
      <AvatarFallback
        className="text-white text-xs font-bold"
        style={{
          background: "linear-gradient(135deg, #3B82F6 0%, #2563EB 100%)",
        }}
      >
        {ctInitials}
      </AvatarFallback>
    </Avatar>
  );

  if (isCollapsed && !isMobile) {
    return (
      <Tooltip delayDuration={0}>
        <TooltipTrigger asChild>
          <div className="flex justify-center">{logo}</div>
        </TooltipTrigger>
        <TooltipContent side="right" className="uppercase">
          {myCT?.name ?? "Academia"}
        </TooltipContent>
      </Tooltip>
    );
  }

  return (
    <div className="flex items-center gap-2 min-w-0 flex-1">
      {logo}
      <p className="text-sm font-bold text-sidebar-foreground truncate leading-tight uppercase">
        {myCT?.name ?? "Academia"}
      </p>
    </div>
  );
}
