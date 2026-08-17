import { Link } from "wouter";
import type { Id } from "@convex/_generated/dataModel";
import { Ban, Check, MoreVertical, User } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { cn } from "@/lib/utils";
import { MEMBERS_ROUTES, isAdminInstructorExempt } from "@/lib/membersRoutes";
import { formatDisplayName } from "@/lib/personAvatar";

export type MemberListRow = {
  _id: Id<"members">;
  name: string;
  email?: string | null;
  phone?: string | null;
  roles?: string[];
  instructorStatus?: string | null;
  paymentStatus?: string | null;
  avatarUrl?: string | null;
};

type MemberListItemProps = {
  member: MemberListRow;
  onApprove?: (id: Id<"members">) => void;
  onReject?: (id: Id<"members">) => void;
};

function getPrimaryRole(roles: string[] | undefined): string {
  if (!roles?.length) return "student";
  if (roles.includes("admin")) return "admin";
  if (roles.includes("instructor")) return "instructor";
  return roles.includes("student") ? "student" : roles[0];
}

export function MemberListItem({ member, onApprove, onReject }: MemberListItemProps) {
  const roles = (member.roles ?? []) as string[];
  const displayName = formatDisplayName(member.name);
  const primaryRole = getPrimaryRole(roles);
  const isPendingInstructor = roles.includes("instructor") && member.instructorStatus === "pending";

  const rawRole = primaryRole.toUpperCase();
  let roleText = "ALUNO";
  if (rawRole === "STUDENT" || rawRole === "ALUNO" || rawRole === "MEMBER") {
    roleText = "ALUNO";
  } else if (rawRole === "INSTRUCTOR" || rawRole === "INSTRUTOR" || rawRole === "PROFESSOR") {
    roleText = "INSTRUTOR";
  } else if (rawRole === "ADMIN") {
    roleText = "ADMIN";
  } else {
    roleText = rawRole;
  }

  const isPaid = member.paymentStatus === "paid";
  const isLate = member.paymentStatus === "late" && !isAdminInstructorExempt(roles);
  const isCancelledMonth = member.paymentStatus === "cancelled_month";

  let statusText = "PENDENTE";
  let badgeClass = "text-white/70 bg-white/10 border-white/24";
  if (isPaid) {
    statusText = "EM DIA";
    badgeClass = "text-emerald-400 bg-emerald-400/12 border-emerald-400/30";
  } else if (isLate) {
    statusText = "ATRASADO";
    badgeClass = "text-red-400 bg-red-400/12 border-red-400/30";
  } else if (isCancelledMonth) {
    statusText = "CANCELOU/MÊS";
    badgeClass = "text-[#90A4AE] bg-[#90A4AE]/15 border-[#90A4AE]/40";
  }

  return (
    <li>
      <Link
        href={MEMBERS_ROUTES.detail(member._id)}
        className="flex items-center justify-between gap-3 p-4 bg-[#141414] border border-white/[0.08] rounded-[24px] mb-3 shadow-[0_6px_16px_rgba(0,0,0,0.15)] hover:bg-[#1a1a1a] hover:border-white/20 transition-all duration-200 min-h-[72px] relative group"
      >
        {/* Left: Avatar with orange glow */}
        <div className="w-10 h-10 rounded-full shrink-0 flex items-center justify-center bg-orange-500/15 text-orange-500 shadow-[0_2px_8px_rgba(255,109,0,0.2)] overflow-hidden transition-transform duration-200 group-hover:scale-105">
          {member.avatarUrl ? (
            <img src={member.avatarUrl} alt={displayName} className="w-full h-full object-cover" />
          ) : (
            <User className="w-5 h-5" />
          )}
        </div>

        {/* Middle: Name and Role */}
        <div className="flex-1 min-w-0">
          <p className="font-bold text-white text-base truncate">{displayName}</p>
          <p className="text-white/54 text-xs font-semibold tracking-wider mt-1">{roleText}</p>
        </div>

        {/* Right: Actions and Badge */}
        <div className="flex items-center gap-2 shrink-0">
          {isPendingInstructor && onApprove && onReject && (
            <DropdownMenu>
              <DropdownMenuTrigger
                asChild
                onClick={(e) => {
                  e.preventDefault();
                  e.stopPropagation();
                }}
              >
                <Button
                  size="icon"
                  variant="ghost"
                  className="h-8 w-8 text-white/50 hover:text-white hover:bg-white/10 rounded-full transition-all"
                >
                  <MoreVertical className="w-4 h-4" />
                </Button>
              </DropdownMenuTrigger>
              <DropdownMenuContent
                align="end"
                className="bg-[#1A1A1A] border-white/[0.08] text-white"
              >
                <DropdownMenuItem
                  onClick={(e) => {
                    e.preventDefault();
                    e.stopPropagation();
                    onApprove(member._id);
                  }}
                  className="cursor-pointer hover:bg-white/5"
                >
                  <Check className="w-4 h-4 mr-2 text-emerald-400" />
                  Aprovar instrutor
                </DropdownMenuItem>
                <DropdownMenuItem
                  onClick={(e) => {
                    e.preventDefault();
                    e.stopPropagation();
                    onReject(member._id);
                  }}
                  className="cursor-pointer hover:bg-white/5"
                >
                  <Ban className="w-4 h-4 mr-2 text-red-500" />
                  Rejeitar
                </DropdownMenuItem>
              </DropdownMenuContent>
            </DropdownMenu>
          )}

          {isPendingInstructor && !onApprove ? (
            <span className="text-amber-400 bg-amber-400/12 border border-amber-400/30 text-[10px] font-extrabold tracking-wider px-3 py-1.5 rounded-full">
              PENDENTE
            </span>
          ) : (
            <span
              className={cn(
                "text-[10px] font-extrabold tracking-wider px-3 py-1.5 rounded-full border transition-all duration-200",
                badgeClass,
              )}
            >
              {statusText}
            </span>
          )}
        </div>
      </Link>
    </li>
  );
}
