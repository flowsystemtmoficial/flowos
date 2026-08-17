export {
  pageEnter,
  tabContent,
  springNav,
  moduleTabSpring,
  staggerItem,
  pageEnterTransition,
  tabContentTransition,
  staggerTransition,
  instantTransition,
} from "@/lib/motion";

import type { Transition, Variants } from "framer-motion";

/** Slower hero entrance for marketing landings */
export const heroEnter: Variants = {
  hidden: { opacity: 0, y: 24 },
  visible: { opacity: 1, y: 0 },
};

export function heroEnterTransition(reducedMotion: boolean): Transition {
  if (reducedMotion) return { duration: 0 };
  return { duration: 0.6, ease: "easeOut" };
}
