import type { ReactNode } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { tabContent, tabContentTransition } from "@/lib/motion";
import { useReducedMotion } from "@/hooks/use-reduced-motion";
import { cn } from "@/lib/utils";

type TabPanelProps = {
  panelKey: string;
  children: ReactNode;
  className?: string;
};

export function TabPanel({ panelKey, children, className }: TabPanelProps) {
  const reducedMotion = useReducedMotion();

  return (
    <AnimatePresence mode="wait">
      <motion.div
        key={panelKey}
        variants={tabContent}
        initial="hidden"
        animate="visible"
        exit="exit"
        transition={tabContentTransition(reducedMotion)}
        className={cn(className)}
      >
        {children}
      </motion.div>
    </AnimatePresence>
  );
}
