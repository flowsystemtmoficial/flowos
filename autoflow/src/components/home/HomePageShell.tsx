import { motion } from "framer-motion";
import type { ReactNode } from "react";

type HomePageShellProps = {
  children: ReactNode;
  className?: string;
};

export function HomePageShell({ children, className }: HomePageShellProps) {
  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.35, ease: "easeOut" }}
      className={`min-h-full flex flex-col ambient-glow ${className ?? ""}`}
    >
      <div className="w-full max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-5 sm:py-6 space-y-6 sm:space-y-8 flex-1">
        {children}
      </div>
    </motion.div>
  );
}
