"use client";

import { motion } from "framer-motion";

import { cn } from "@/lib/utils";
import { useActiveSection, type SectionId } from "../hooks/use-active-section";

export const transitionClass = "transition-all duration-300 ease-[var(--hub-ease-out-expo)]";

type HomeNavLink = {
  label: string;
  href: string;
  id: SectionId;
};

const homeNavLinks: HomeNavLink[] = [
  { label: "Projetos", href: "#projects", id: "projects" },
  { label: "Stack", href: "#stack", id: "stack" },
  { label: "Contato", href: "#contact", id: "contact" },
];

function HomeNavLinkItem({
  href,
  label,
  isActive,
}: {
  href: string;
  label: string;
  isActive: boolean;
}) {
  return (
    <a
      href={href}
      className={cn(
        "relative py-1",
        transitionClass,
        isActive ? "text-amber-500" : "text-neutral-300 hover:text-amber-500",
      )}
    >
      {label}
      {isActive && (
        <motion.span
          layoutId="nav-indicator"
          className="absolute inset-x-0 -bottom-0.5 h-px bg-amber-500"
          transition={{ type: "spring", stiffness: 380, damping: 30 }}
        />
      )}
    </a>
  );
}

type SiteNavProps = {
  name: string;
  avatarUrl: string;
};

export function SiteNav({ name, avatarUrl }: SiteNavProps) {
  const activeSection = useActiveSection();

  return (
    <nav className="fixed top-0 inset-x-0 z-50 backdrop-blur-md bg-neutral-950/70 border-b border-white/5">
      <div className="mx-auto max-w-7xl px-6 py-5 flex justify-between items-center">
        <a
          href="#top"
          className={cn("block", transitionClass)}
          aria-label={`Ir para o topo — ${name}`}
        >
          <img
            src={avatarUrl}
            alt=""
            width={36}
            height={36}
            className="h-9 w-9 rounded-full object-cover ring-1 ring-amber-500/40 grayscale-[20%] hover:ring-amber-500/70"
          />
        </a>

        <div className="flex gap-8 text-sm">
          {homeNavLinks.map((link) => (
            <HomeNavLinkItem
              key={link.id}
              href={link.href}
              label={link.label}
              isActive={activeSection === link.id}
            />
          ))}
        </div>
      </div>
    </nav>
  );
}
