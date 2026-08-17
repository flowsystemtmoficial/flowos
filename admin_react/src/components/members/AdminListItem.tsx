import type { Id } from "@convex/_generated/dataModel";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { MoreVertical, Trash2, User } from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { cn } from "@/lib/utils";
import { formatDisplayName, getAvatarColor, getInitials } from "@/lib/personAvatar";
import { useIsMobile } from "@/hooks/use-mobile";

export type AdminListRow = {
  _id: Id<"users">;
  name: string;
  email: string;
  avatarUrl?: string | null;
  createdAt: number;
};

type AdminListItemProps = {
  admin: AdminListRow;
  isSelf?: boolean;
  onRemove?: (admin: { _id: string; name: string; email: string }) => void;
};

export function AdminListItem({ admin, isSelf, onRemove }: AdminListItemProps) {
  const isMobile = useIsMobile();
  const displayName = formatDisplayName(admin.name);
  const sinceLabel = format(admin.createdAt, "dd MMM yyyy", { locale: ptBR });

  if (isMobile) {
    return (
      <li>
        <div className="flex items-center justify-between gap-3 p-4 bg-[#141414] border border-white/[0.08] rounded-[24px] mb-3 shadow-[0_6px_16px_rgba(0,0,0,0.15)] min-h-[72px]">
          <div className="w-10 h-10 rounded-full shrink-0 flex items-center justify-center bg-orange-500/15 text-orange-500 shadow-[0_2px_8px_rgba(255,109,0,0.2)] overflow-hidden">
            {admin.avatarUrl ? (
              <img src={admin.avatarUrl} alt={displayName} className="w-full h-full object-cover" />
            ) : (
              <User className="w-5 h-5" />
            )}
          </div>

          <div className="flex-1 min-w-0">
            <div className="flex items-center gap-2">
              <p className="font-bold text-white text-base truncate">{displayName}</p>
              {isSelf && (
                <Badge
                  variant="outline"
                  className="text-[9px] px-1.5 py-0 h-5 uppercase bg-primary/10 border-primary/25 text-primary shrink-0"
                >
                  Você
                </Badge>
              )}
            </div>
            <p className="text-white/54 text-xs font-semibold tracking-wider mt-1">ADMIN</p>
          </div>

          <div className="shrink-0 flex items-center gap-1.5">
            <span className="text-[10px] text-white/40 tabular-nums whitespace-nowrap">
              {sinceLabel}
            </span>
            {!isSelf && onRemove && (
              <DropdownMenu>
                <DropdownMenuTrigger asChild>
                  <Button
                    size="icon"
                    variant="ghost"
                    className="shrink-0 h-9 w-9 text-white/60 hover:text-white hover:bg-white/10 rounded-full"
                  >
                    <MoreVertical className="w-4 h-4" />
                  </Button>
                </DropdownMenuTrigger>
                <DropdownMenuContent align="end">
                  <DropdownMenuItem
                    className="text-destructive focus:text-destructive"
                    onClick={() =>
                      onRemove({
                        _id: admin._id,
                        name: admin.name,
                        email: admin.email,
                      })
                    }
                  >
                    <Trash2 className="w-4 h-4 mr-2" />
                    Remover acesso admin
                  </DropdownMenuItem>
                </DropdownMenuContent>
              </DropdownMenu>
            )}
          </div>
        </div>
      </li>
    );
  }

  return (
    <li>
      <div className="flex items-center gap-3 py-2.5 px-3 md:py-3 hover:bg-muted/30 transition-colors min-h-[52px]">
        <div
          className={cn(
            "w-10 h-10 rounded-xl flex items-center justify-center text-white text-xs font-bold shrink-0 overflow-hidden ring-1 ring-white/10",
            admin.avatarUrl ? "" : getAvatarColor(admin._id),
          )}
        >
          {admin.avatarUrl ? (
            <img src={admin.avatarUrl} alt={displayName} className="w-full h-full object-cover" />
          ) : (
            getInitials(admin.name)
          )}
        </div>

        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2 flex-wrap">
            <p className="font-medium text-sm truncate">{displayName}</p>
            {isSelf && (
              <Badge
                variant="outline"
                className="text-[9px] px-1.5 py-0 h-5 uppercase bg-primary/10 border-primary/25 text-primary"
              >
                Você
              </Badge>
            )}
          </div>
          <p className="text-xs text-muted-foreground truncate">{admin.email}</p>
          <p className="hidden md:block text-[10px] text-muted-foreground mt-1">
            Desde {sinceLabel}
          </p>
        </div>

        <div className="flex items-center gap-1.5 shrink-0">
          <span className="md:hidden text-[10px] text-muted-foreground tabular-nums whitespace-nowrap">
            {sinceLabel}
          </span>
          {!isSelf && onRemove && (
            <DropdownMenu>
              <DropdownMenuTrigger asChild>
                <Button size="icon" variant="ghost" className="shrink-0 h-9 w-9">
                  <MoreVertical className="w-4 h-4" />
                </Button>
              </DropdownMenuTrigger>
              <DropdownMenuContent align="end">
                <DropdownMenuItem
                  className="text-destructive focus:text-destructive"
                  onClick={() =>
                    onRemove({
                      _id: admin._id,
                      name: admin.name,
                      email: admin.email,
                    })
                  }
                >
                  <Trash2 className="w-4 h-4 mr-2" />
                  Remover acesso admin
                </DropdownMenuItem>
              </DropdownMenuContent>
            </DropdownMenu>
          )}
        </div>
      </div>
    </li>
  );
}
