import { cn } from "@/lib/utils";

type LandingNavLinkProps = {
  href: string;
  label: string;
  active?: boolean;
  onClick?: () => void;
  className?: string;
};

export function LandingNavLink({ href, label, active, onClick, className }: LandingNavLinkProps) {
  return (
    <a
      href={href}
      onClick={onClick}
      className={cn(
        "text-sm font-medium transition-colors",
        active ? "text-primary" : "text-muted-foreground hover:text-foreground",
        className,
      )}
    >
      {label}
    </a>
  );
}
