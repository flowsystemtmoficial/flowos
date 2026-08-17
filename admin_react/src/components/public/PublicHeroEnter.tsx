import { motion } from "framer-motion";
import type { ReactNode } from "react";
import { heroEnter, heroEnterTransition } from "@/lib/public-motion";
import { useReducedMotion } from "@/hooks/use-reduced-motion";
import { cn } from "@/lib/utils";

type PublicHeroEnterProps = {
  children: ReactNode;
  className?: string;
};

export function PublicHeroEnter({ children, className }: PublicHeroEnterProps) {
  const reducedMotion = useReducedMotion();

  return (
    <motion.div
      variants={heroEnter}
      initial="hidden"
      animate="visible"
      transition={heroEnterTransition(reducedMotion)}
      className={cn(className)}
    >
      {children}
    </motion.div>
  );
}
