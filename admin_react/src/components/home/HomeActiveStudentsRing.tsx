import { Link } from "wouter";
import { Users } from "lucide-react";
import { cn } from "@/lib/utils";
import { Skeleton } from "@/components/ui/skeleton";
import { MEMBERS_ROUTES } from "@/lib/membersRoutes";
import { HOME_INTERACTIVE_CARD } from "./HomeSection";

type HomeActiveStudentsRingProps = {
  activeStudents: number;
  onTimePercent: number;
  loading?: boolean;
  href?: string;
  variant?: "card" | "embedded";
  className?: string;
};

function RingChart({ percent }: { percent: number }) {
  const radius = 54;
  const stroke = 9;
  const size = 132;
  const center = size / 2;
  const circumference = 2 * Math.PI * radius;
  const clamped = Math.max(0, Math.min(100, percent));
  const offset = circumference - (clamped / 100) * circumference;
  const gradientId = "home-active-students-ring-gradient";

  return (
    <div className="relative mx-auto" style={{ width: size, height: size }}>
      <svg className="w-full h-full -rotate-90" viewBox={`0 0 ${size} ${size}`} aria-hidden>
        <defs>
          <linearGradient id={gradientId} x1="0%" y1="0%" x2="100%" y2="100%">
            <stop offset="0%" stopColor="#FDBA74" />
            <stop offset="100%" stopColor="#F97316" />
          </linearGradient>
        </defs>
        <circle
          cx={center}
          cy={center}
          r={radius}
          fill="none"
          stroke="currentColor"
          strokeWidth={stroke}
          className="text-muted/30"
        />
        <circle
          cx={center}
          cy={center}
          r={radius}
          fill="none"
          stroke={`url(#${gradientId})`}
          strokeWidth={stroke}
          strokeLinecap="round"
          strokeDasharray={circumference}
          strokeDashoffset={offset}
          className="transition-all duration-700 ease-out"
        />
      </svg>
      <div className="absolute inset-0 flex flex-col items-center justify-center gap-1">
        <Users className="w-4 h-4 text-muted-foreground" strokeWidth={2.25} />
        <span className="text-2xl font-black text-foreground leading-none tracking-tight">
          {clamped}%
        </span>
      </div>
    </div>
  );
}

function RingSkeleton() {
  return (
    <div className="flex flex-col items-center gap-4 py-2">
      <Skeleton className="h-[132px] w-[132px] rounded-full" />
      <Skeleton className="h-3 w-56 max-w-full rounded-md" />
    </div>
  );
}

export function HomeActiveStudentsRing({
  activeStudents,
  onTimePercent,
  loading,
  href = MEMBERS_ROUTES.alunos,
  variant = "embedded",
  className,
}: HomeActiveStudentsRingProps) {
  const shellClass =
    variant === "card" ? cn(HOME_INTERACTIVE_CARD, "block px-4 py-5 sm:px-5 sm:py-6") : "px-1 py-1";

  if (loading) {
    return (
      <div className={cn(shellClass, className)}>
        <RingSkeleton />
      </div>
    );
  }

  const label = (
    <p className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground text-center">
      {activeStudents} alunos ativos
      <span className="mx-2 text-muted-foreground/40">|</span>
      {onTimePercent}% em dia
    </p>
  );

  const inner = (
    <div className="flex flex-col items-center gap-4 py-1">
      <RingChart percent={onTimePercent} />
      {label}
    </div>
  );

  if (!href) {
    return <div className={cn(shellClass, className)}>{inner}</div>;
  }

  return (
    <Link href={href} className={cn(shellClass, "hover:scale-[1.01]", className)}>
      {inner}
    </Link>
  );
}
