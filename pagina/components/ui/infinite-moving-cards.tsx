import React, { useEffect, useState } from "react";
import { cn } from "@/lib/utils";

/** Aceternity-style infinite horizontal marquee of quote cards. */
export const InfiniteMovingCards = ({
  items,
  direction = "left",
  speed = "slow",
  pauseOnHover = true,
  className,
}: {
  items: { quote: string; name: string; title: string }[];
  direction?: "left" | "right";
  speed?: "fast" | "normal" | "slow";
  pauseOnHover?: boolean;
  className?: string;
}) => {
  const containerRef = React.useRef<HTMLDivElement>(null);
  const scrollerRef = React.useRef<HTMLUListElement>(null);
  const [start, setStart] = useState(false);

  useEffect(() => {
    const container = containerRef.current;
    const scroller = scrollerRef.current;
    if (!container || !scroller) return;

    // Guard against double-invocation duplicating nodes twice.
    if (scroller.children.length <= items.length) {
      Array.from(scroller.children).forEach((item) => {
        scroller.appendChild(item.cloneNode(true));
      });
    }

    container.style.setProperty(
      "--animation-direction",
      direction === "left" ? "forwards" : "reverse",
    );
    const durations = { fast: "20s", normal: "40s", slow: "80s" };
    container.style.setProperty("--animation-duration", durations[speed]);
    setStart(true);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return (
    <div
      ref={containerRef}
      className={cn(
        "scroller relative z-20 max-w-7xl overflow-hidden [mask-image:linear-gradient(to_right,transparent,black_12%,black_88%,transparent)]",
        className,
      )}
    >
      <ul
        ref={scrollerRef}
        className={cn(
          "flex w-max min-w-full shrink-0 flex-nowrap gap-5 py-4",
          start && "animate-scroll",
          pauseOnHover && "hover:[animation-play-state:paused]",
        )}
      >
        {items.map((item) => (
          <li
            key={item.name}
            className="relative w-[340px] max-w-full shrink-0 rounded-2xl border border-border bg-card px-8 py-7 transition-colors duration-300 hover:border-primary/50 md:w-[440px]"
          >
            <span
              aria-hidden
              className="absolute -top-2 left-6 font-display text-6xl text-primary/25 select-none"
            >
              &ldquo;
            </span>
            <blockquote>
              <span className="relative z-20 text-sm leading-relaxed text-foreground/85">
                {item.quote}
              </span>
              <div className="relative z-20 mt-6 flex items-center gap-3">
                <span className="h-px w-8 bg-primary" />
                <div className="flex flex-col gap-0.5">
                  <span className="font-display text-sm tracking-[0.15em] text-foreground uppercase">
                    {item.name}
                  </span>
                  <span className="text-xs text-muted-foreground">
                    {item.title}
                  </span>
                </div>
              </div>
            </blockquote>
          </li>
        ))}
      </ul>
    </div>
  );
};
