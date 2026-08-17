import { motion } from "framer-motion";
import { LandingImage } from "./LandingImage";

interface SponsorsMarqueeProps {
  sponsors?: Array<{
    _id: string;
    name: string;
    logoUrl?: string | null;
    website?: string;
  }>;
}

export function SponsorsMarquee({ sponsors = [] }: SponsorsMarqueeProps) {
  if (sponsors.length === 0) return null;

  // Duplicate sponsors to ensure seamless infinite scroll
  // We need enough items to fill the screen twice for a smooth loop
  const duplicatedSponsors = [
    ...sponsors,
    ...sponsors,
    ...sponsors,
    ...sponsors,
    ...sponsors,
    ...sponsors,
  ].slice(0, Math.max(12, sponsors.length * 4));

  return (
    <div className="w-full bg-black/90 py-6 overflow-hidden flex flex-col justify-center relative">
      <div className="absolute inset-y-0 left-0 w-24 bg-gradient-to-r from-black/90 to-transparent z-10 pointer-events-none" />
      <div className="absolute inset-y-0 right-0 w-24 bg-gradient-to-l from-black/90 to-transparent z-10 pointer-events-none" />

      <div className="flex w-[200%]">
        <motion.div
          className="flex items-center gap-16 pr-16"
          animate={{ x: ["0%", "-50%"] }}
          transition={{
            repeat: Infinity,
            ease: "linear",
            duration: 20, // Adjust speed here
          }}
        >
          {duplicatedSponsors.map((s, idx) => (
            <div
              key={`${s._id}-${idx}`}
              className="flex-shrink-0 flex items-center justify-center transition-opacity"
              title={s.name}
            >
              {s.logoUrl ? (
                <LandingImage src={s.logoUrl} alt={s.name} className="h-12 w-auto object-contain" />
              ) : (
                <span className="text-xl font-display uppercase font-bold text-white tracking-wider">
                  {s.name}
                </span>
              )}
            </div>
          ))}
        </motion.div>
      </div>
    </div>
  );
}
