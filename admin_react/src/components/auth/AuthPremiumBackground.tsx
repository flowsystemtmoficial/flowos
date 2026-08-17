import { Sparkles } from "lucide-react";
import { useId } from "react";
import { FIGHTFLOW_BRAND_COLOR } from "@/lib/brand";
import { cn } from "@/lib/utils";

type AuthPremiumBackgroundProps = {
  primaryColor?: string;
  className?: string;
};

export function AuthPremiumBackground({
  primaryColor = FIGHTFLOW_BRAND_COLOR,
  className,
}: AuthPremiumBackgroundProps) {
  const patternId = useId().replace(/:/g, "");

  return (
    <div
      className={cn("pointer-events-none absolute inset-0 overflow-hidden", className)}
      aria-hidden
    >
      <div className="absolute inset-0 bg-[#050505]" />

      <svg
        className="absolute inset-0 h-full w-full opacity-[0.35]"
        xmlns="http://www.w3.org/2000/svg"
        preserveAspectRatio="xMidYMid slice"
      >
        <defs>
          <pattern
            id={`auth-mesh-${patternId}`}
            width="120"
            height="104"
            patternUnits="userSpaceOnUse"
            patternTransform="scale(1.2)"
          >
            <path
              d="M60 0 L120 30 L120 74 L60 104 L0 74 L0 30 Z"
              fill="none"
              stroke="rgba(255,255,255,0.04)"
              strokeWidth="0.5"
            />
            <path
              d="M60 0 L120 30 M120 30 L120 74 M120 74 L60 104 M60 104 L0 74 M0 74 L0 30 M0 30 L60 0 M60 0 L60 52 M60 52 L120 74 M60 52 L0 74"
              fill="none"
              stroke="rgba(255,255,255,0.03)"
              strokeWidth="0.5"
            />
          </pattern>
        </defs>
        <rect width="100%" height="100%" fill={`url(#auth-mesh-${patternId})`} />
      </svg>

      <div
        className="absolute -top-[10%] left-1/2 h-[50%] w-[90%] -translate-x-1/2 rounded-full blur-[100px]"
        style={{ backgroundColor: `${primaryColor}26` }}
      />
      <div
        className="absolute -bottom-[5%] left-1/2 h-[35%] w-[80%] -translate-x-1/2 rounded-full blur-[90px]"
        style={{ backgroundColor: `${primaryColor}1a` }}
      />

      <Sparkles className="absolute bottom-8 right-6 h-4 w-4 text-white/15" strokeWidth={1.5} />
    </div>
  );
}
