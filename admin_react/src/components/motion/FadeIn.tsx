import { motion, type HTMLMotionProps } from "framer-motion";
import { pageEnter, pageEnterTransition } from "@/lib/motion";
import { useReducedMotion } from "@/hooks/use-reduced-motion";
import { cn } from "@/lib/utils";

type FadeInProps = HTMLMotionProps<"div"> & {
  ambientGlow?: boolean;
  delay?: number;
};

export function FadeIn({
  className,
  ambientGlow = false,
  delay = 0,
  children,
  ...props
}: FadeInProps) {
  const reducedMotion = useReducedMotion();
  const transition = pageEnterTransition(reducedMotion);
  if (!reducedMotion && delay > 0) {
    transition.delay = delay;
  }

  return (
    <motion.div
      variants={pageEnter}
      initial="hidden"
      animate="visible"
      transition={transition}
      className={cn(ambientGlow && "ambient-glow", className)}
      {...props}
    >
      {children}
    </motion.div>
  );
}
