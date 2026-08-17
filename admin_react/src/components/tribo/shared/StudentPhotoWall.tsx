import { motion } from "framer-motion";
import type { CSSProperties } from "react";
import { LandingImage } from "@/components/landing/LandingImage";
import { cn } from "@/lib/utils";

export type StudentPhoto = { avatarUrl: string };

const MOSAIC_SPANS = [
  "col-span-2 row-span-2",
  "col-span-1 row-span-1",
  "col-span-1 row-span-1",
  "col-span-1 row-span-2",
  "col-span-1 row-span-1",
  "col-span-2 row-span-1",
  "col-span-1 row-span-1",
  "col-span-1 row-span-1",
  "col-span-1 row-span-1",
  "col-span-1 row-span-1",
  "col-span-1 row-span-1",
  "col-span-1 row-span-1",
];

export function MarqueeRow({
  students,
  reverse = false,
  size = "md",
}: {
  students: StudentPhoto[];
  reverse?: boolean;
  size?: "sm" | "md" | "lg";
}) {
  const doubled = [...students, ...students];
  const photoSize =
    size === "lg"
      ? "w-16 h-16 sm:w-20 sm:h-20 md:w-24 md:h-24"
      : size === "sm"
        ? "w-14 h-14 sm:w-16 sm:h-16"
        : "w-16 h-16 sm:w-20 sm:h-20";
  const duration = reverse ? "45s" : "55s";

  return (
    <div className="relative overflow-hidden group/marquee">
      <div
        className={cn(
          "flex w-max gap-4 sm:gap-5 py-2",
          reverse ? "animate-marquee-reverse" : "animate-marquee",
          "group-hover/marquee:[animation-play-state:paused]",
        )}
        style={{ "--marquee-duration": duration } as CSSProperties}
      >
        {doubled.map((student, i) => (
          <div
            key={`${student.avatarUrl}-${i}`}
            className={cn(
              "shrink-0 rounded-full overflow-hidden border-2 border-border/40",
              "transition-all duration-300 hover:scale-110 hover:border-primary hover:shadow-[0_0_20px_rgba(234,179,8,0.35)]",
              photoSize,
            )}
          >
            <LandingImage
              src={student.avatarUrl}
              alt=""
              loading="lazy"
              className="w-full h-full object-cover grayscale-[30%] hover:grayscale-0 transition-all duration-500"
            />
          </div>
        ))}
      </div>
    </div>
  );
}

export function FeaturedMosaic({
  students,
  className,
}: {
  students: StudentPhoto[];
  className?: string;
}) {
  const featured = students.slice(0, 12);

  return (
    <div
      className={cn(
        "grid grid-cols-3 sm:grid-cols-4 auto-rows-[64px] sm:auto-rows-[80px] md:auto-rows-[120px] gap-1.5 sm:gap-3",
        className,
      )}
    >
      {featured.map((student, i) => (
        <motion.div
          key={`mosaic-${i}`}
          initial={{ opacity: 0, scale: 0.9 }}
          whileInView={{ opacity: 1, scale: 1 }}
          viewport={{ once: true }}
          transition={{ duration: 0.4, delay: i * 0.05 }}
          className={cn(
            "relative overflow-hidden rounded-lg border border-border/50",
            "group transition-all duration-300 hover:border-primary hover:shadow-[0_0_24px_rgba(234,179,8,0.25)]",
            MOSAIC_SPANS[i % MOSAIC_SPANS.length],
          )}
        >
          <LandingImage
            src={student.avatarUrl}
            alt=""
            loading="lazy"
            className="absolute inset-0 w-full h-full object-cover grayscale-[20%] group-hover:grayscale-0 group-hover:scale-105 transition-all duration-700"
          />
          <div className="absolute inset-0 bg-gradient-to-t from-background/40 via-transparent to-transparent opacity-0 group-hover:opacity-100 transition-opacity" />
        </motion.div>
      ))}
    </div>
  );
}
