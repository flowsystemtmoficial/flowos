import type { ReactNode } from "react";
import { motion } from "framer-motion";
import { pageEnter, staggerTransition } from "@/lib/motion";
import { useReducedMotion } from "@/hooks/use-reduced-motion";
import { cn } from "@/lib/utils";

type StaggerListProps = {
  children: ReactNode;
  className?: string;
  as?: "div" | "ul" | "ol";
};

export function StaggerList({ children, className, as: Component = "div" }: StaggerListProps) {
  const MotionComponent = motion[Component];

  return <MotionComponent className={className}>{children}</MotionComponent>;
}

type StaggerItemProps = {
  children: ReactNode;
  index: number;
  className?: string;
  step?: number;
  as?: "div" | "li";
};

export function StaggerItem({
  children,
  index,
  className,
  step = 0.04,
  as: Component = "div",
}: StaggerItemProps) {
  const reducedMotion = useReducedMotion();
  const MotionComponent = motion[Component];

  return (
    <MotionComponent
      variants={pageEnter}
      initial="hidden"
      animate="visible"
      transition={staggerTransition(index, reducedMotion, step)}
      className={cn(className)}
    >
      {children}
    </MotionComponent>
  );
}
