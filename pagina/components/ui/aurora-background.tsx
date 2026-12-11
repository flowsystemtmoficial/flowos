"use client";

import { cn } from "@/lib/utils";
import React, { ReactNode } from "react";

interface AuroraBackgroundProps extends React.HTMLAttributes<HTMLDivElement> {
  children: ReactNode;
  showRadialGradient?: boolean;
}

export const AuroraBackground = ({
  className,
  children,
  showRadialGradient = true,
  ...props
}: AuroraBackgroundProps) => {
  return (
    <div
      className={cn(
        "relative flex flex-col min-h-screen bg-neutral-950 transition-colors duration-300",
        className
      )}
      {...props}
    >
      <div className="absolute inset-0 overflow-hidden pointer-events-none z-0">
        <div
          className={cn(
            `
            [--dark-gradient:linear-gradient(to_bottom,rgba(10,12,16,1)_0%,rgba(10,12,16,0.9)_100%)]
            [--aurora:radial-gradient(circle_at_50%_50%,color-mix(in_srgb,var(--primary)_15%,transparent)_0%,color-mix(in_srgb,var(--primary)_8%,transparent)_40%,transparent_100%)]
            [background-image:var(--dark-gradient),var(--aurora)]
            [background-size:300%,_200%]
            [background-position:50%_50%,_50%_50%]
            filter blur-[50px]
            after:content-[""] after:absolute after:inset-0
            after:[background-image:var(--dark-gradient),var(--aurora)]
            after:[background-size:200%,_100%] 
            after:animate-aurora after:[background-attachment:fixed]
            opacity-70
            absolute -inset-[10px]`,
            showRadialGradient &&
              `[mask-image:radial-gradient(ellipse_at_top,black_40%,transparent_90%)]`
          )}
        />
      </div>
      <div className="relative z-10 w-full">{children}</div>
    </div>
  );
};
