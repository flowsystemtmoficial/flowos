import type { Transition, Variants } from "framer-motion";

export const pageEnter: Variants = {
  hidden: { opacity: 0, y: 8 },
  visible: { opacity: 1, y: 0 },
};

export const tabContent: Variants = {
  hidden: { opacity: 0, y: 6 },
  visible: { opacity: 1, y: 0 },
  exit: { opacity: 0, y: -4 },
};

export const springNav: Transition = {
  type: "spring",
  bounce: 0.25,
  duration: 0.5,
};

export const moduleTabSpring: Transition = {
  type: "spring",
  stiffness: 380,
  damping: 30,
};

export function staggerItem(index: number, step = 0.04): Transition {
  return {
    delay: index * step,
    duration: 0.25,
    ease: "easeOut",
  };
}

export function pageEnterTransition(reducedMotion: boolean): Transition {
  if (reducedMotion) return { duration: 0 };
  return { duration: 0.35, ease: "easeOut" };
}

export function tabContentTransition(reducedMotion: boolean): Transition {
  if (reducedMotion) return { duration: 0 };
  return { duration: 0.2, ease: "easeOut" };
}

export function staggerTransition(index: number, reducedMotion: boolean, step = 0.04): Transition {
  if (reducedMotion) return { duration: 0 };
  return staggerItem(index, step);
}

export const instantTransition: Transition = { duration: 0 };
