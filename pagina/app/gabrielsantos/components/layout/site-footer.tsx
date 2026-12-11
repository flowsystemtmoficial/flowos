"use client";

import { motion } from "framer-motion";

import { cn } from "@/lib/utils";
import type { HubPublicProduct, HubPublicProfile } from "../../data";
import { HubContactForm } from "../HubContactForm";
import { ScrollReveal } from "../motion/scroll-reveal";
import { StaggerChildren, StaggerItem } from "../motion/stagger-children";
import { transitionClass } from "./site-nav";

type SiteFooterProps = {
  profile: HubPublicProfile;
  products?: HubPublicProduct[];
};

function resolveContactHref(url: string, platform: string): string {
  const key = platform.toLowerCase();
  if (key === "email" && !url.startsWith("mailto:")) {
    return `mailto:${url}`;
  }
  return url;
}

export function SiteFooter({ profile, products = [] }: SiteFooterProps) {
  const emailLink = profile.socialLinks.find((link) => link.platform.toLowerCase() === "email");
  const otherLinks = profile.socialLinks.filter((link) => link.platform.toLowerCase() !== "email");

  return (
    <footer
      id="contact"
      className="scroll-mt-20 mx-auto max-w-7xl px-6 py-28 border-t border-neutral-900"
    >
      <ScrollReveal>
        <div className="flex flex-col md:flex-row justify-between items-start md:items-end gap-12">
          <div>
            <span className="block text-xs tracking-[0.2em] uppercase text-amber-500 mb-4">
              Contato
            </span>
            <h2 className="text-4xl lg:text-5xl font-serif text-neutral-50 mb-8 text-balance max-w-xl">
              Vamos construir o <span className="italic">próximo</span>?
            </h2>
            {emailLink && (
              <motion.a
                href={resolveContactHref(emailLink.url, emailLink.platform)}
                className="inline-block text-2xl font-serif text-amber-500 underline underline-offset-8 decoration-amber-500/40"
                whileHover={{ textDecorationColor: "rgb(245 158 11)" }}
                transition={{ duration: 0.3 }}
              >
                {emailLink.url.replace(/^mailto:/, "")}
              </motion.a>
            )}
          </div>
          {otherLinks.length > 0 && (
            <StaggerChildren className="flex flex-col items-start md:items-end gap-4" stagger={0.06}>
              <StaggerItem>
                <span className="text-[10px] tracking-widest uppercase text-neutral-600">Redes</span>
              </StaggerItem>
              <StaggerItem>
                <div className="flex flex-wrap gap-x-6 gap-y-3 text-sm md:justify-end">
                  {otherLinks.map((link) => (
                    <a
                      key={`${link.platform}-${link.url}`}
                      href={resolveContactHref(link.url, link.platform)}
                      target="_blank"
                      rel="noreferrer noopener"
                      className={cn("text-neutral-400 hover:text-amber-500", transitionClass)}
                    >
                      {link.platform}
                    </a>
                  ))}
                </div>
              </StaggerItem>
            </StaggerChildren>
          )}
        </div>
      </ScrollReveal>
      <ScrollReveal delay={0.05}>
        <div className="mt-16 max-w-lg">
          <HubContactForm
            products={products.map((p) => ({ slug: p.slug, name: p.name }))}
            variant="gabrielsantos"
          />
        </div>
      </ScrollReveal>
      <ScrollReveal delay={0.1}>
        <div className="mt-20 pt-8 border-t border-white/5 flex flex-wrap justify-between items-center gap-4">
          <p className="text-[10px] text-neutral-600 uppercase tracking-widest">
            © {new Date().getFullYear()} {profile.name}
          </p>
          <p className="text-[10px] text-neutral-600 uppercase tracking-widest">
            Construído com cuidado
          </p>
        </div>
      </ScrollReveal>
    </footer>
  );
}
