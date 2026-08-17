import type { ReactNode } from "react";
import { motion } from "framer-motion";
import { pageEnter, pageEnterTransition } from "@/lib/motion";
import { useReducedMotion } from "@/hooks/use-reduced-motion";

type RouteContentMotionProps = {
  routeKey: string;
  children: ReactNode;
};

export default function RouteContentMotion({ routeKey, children }: RouteContentMotionProps) {
  const reducedMotion = useReducedMotion();

  return (
    <motion.div
      key={routeKey}
      variants={pageEnter}
      initial="hidden"
      animate="visible"
      exit="hidden"
      transition={pageEnterTransition(reducedMotion)}
      className="w-full"
    >
      {children}
    </motion.div>
  );
}
