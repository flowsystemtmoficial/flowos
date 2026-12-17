"use client";

import { motion } from "framer-motion";
import { ExternalLink } from "lucide-react";

import { cn } from "@/lib/utils";
import {
  DEFAULT_PORTRAIT_URL,
  STACK_GROUPS,
  toEditorialProductCard,
  type HubPublicProduct,
  type HubPublicProfile,
} from "../data";
import { PageShell } from "./layout/page-shell";
import { transitionClass } from "./layout/site-nav";
import { ScrollReveal } from "./motion/scroll-reveal";
import { StaggerChildren, StaggerItem } from "./motion/stagger-children";

type GabrielsantosHubProps = {
  profile: HubPublicProfile;
  products: HubPublicProduct[];
};

export function GabrielsantosHub({ profile, products }: GabrielsantosHubProps) {
  const portrait = profile.avatarUrl ?? DEFAULT_PORTRAIT_URL;
  const editorialProducts = [...products]
    .sort((a, b) => a.sortOrder - b.sortOrder)
    .map(toEditorialProductCard);
  const productCount = String(editorialProducts.length).padStart(2, "0");

  return (
    <PageShell profile={profile} products={products}>
      <section className="mx-auto max-w-7xl px-6 pt-32 lg:pt-40 pb-24">
        <div className="flex flex-col lg:flex-row gap-16 items-end">
          <StaggerChildren className="lg:w-[65%]">
            <StaggerItem>
              <span className="inline-block text-amber-500 text-xs font-medium tracking-[0.2em] uppercase mb-8">
                Desenvolvedor Full Stack
              </span>
            </StaggerItem>
            <StaggerItem>
              <h1 className="font-serif text-5xl md:text-6xl lg:text-7xl text-neutral-50 leading-[1.05] text-balance mb-8">
                {profile.name}
                <span className="text-amber-500">.</span>
                <br />
                <span className="italic text-neutral-400">{profile.tagline}</span>
              </h1>
            </StaggerItem>
            <StaggerItem>
              <p className="text-base lg:text-lg max-w-[58ch] text-pretty text-neutral-400 leading-relaxed whitespace-pre-line">
                {profile.bio}
              </p>
            </StaggerItem>
            <StaggerItem>
              <div className="flex flex-wrap gap-4 mt-10">
                <motion.a
                  href="#projects"
                  className="text-sm font-medium text-neutral-950 bg-amber-500 px-5 py-3 rounded-full"
                  whileHover={{ scale: 1.03, boxShadow: "0 8px 30px rgba(245, 158, 11, 0.25)" }}
                  whileTap={{ scale: 0.98 }}
                  transition={{ duration: 0.2 }}
                >
                  Ver projetos
                </motion.a>
                <motion.a
                  href="#contact"
                  className={cn(
                    "text-sm font-medium text-neutral-50 ring-1 ring-white/15 px-5 py-3 rounded-full hover:ring-amber-500 hover:text-amber-500",
                    transitionClass,
                  )}
                  whileHover={{ scale: 1.03 }}
                  whileTap={{ scale: 0.98 }}
                  transition={{ duration: 0.2 }}
                >
                  Entrar em contato
                </motion.a>
              </div>
            </StaggerItem>
          </StaggerChildren>

          <StaggerChildren className="lg:w-[35%] w-full" delay={0.2}>
            <StaggerItem>
              <div className="w-full aspect-[4/5] overflow-hidden rounded-[min(1vw,12px)] ring-1 ring-white/5 bg-neutral-900">
                <motion.img
                  src={portrait}
                  alt={`Retrato de ${profile.name}`}
                  width={800}
                  height={1024}
                  className="w-full h-full object-cover grayscale-[20%]"
                  whileHover={{ scale: 1.02, filter: "grayscale(0%)" }}
                  transition={{ duration: 0.7, ease: [0.22, 1, 0.36, 1] }}
                />
              </div>
            </StaggerItem>
          </StaggerChildren>
        </div>
      </section>

      <section
        id="projects"
        className="scroll-mt-20 bg-neutral-900/20 py-28 border-y border-neutral-900"
      >
        <div className="mx-auto max-w-7xl px-6">
          <ScrollReveal className="mb-20 flex items-end justify-between gap-8 flex-wrap">
            <div>
              <span className="block text-xs tracking-[0.2em] uppercase text-amber-500 mb-4">
                Projetos selecionados
              </span>
              <h2 className="font-serif text-4xl lg:text-5xl text-neutral-50 max-w-2xl text-balance">
                SaaS construídos do zero — do banco à interface, com demos ao vivo.
              </h2>
            </div>
            <span className="text-xs tracking-widest uppercase text-neutral-600">
              [ {productCount} produtos ]
            </span>
          </ScrollReveal>

          <div className="flex flex-col gap-32">
            {editorialProducts.map((product) => (
              <ScrollReveal
                key={product._id}
                direction={product.reverse ? "right" : "left"}
                className="group"
              >
                <article>
                  <div className="flex flex-col lg:flex-row gap-12 items-center">
                    <div className={`lg:w-1/2 w-full ${product.reverse ? "lg:order-2" : "lg:order-1"}`}>
                      <div className="relative block w-full aspect-[16/10] overflow-hidden rounded-[min(1vw,12px)] ring-1 ring-white/5 bg-neutral-900">
                        <motion.img
                          src={product.imageUrl}
                          alt={product.name}
                          width={1280}
                          height={800}
                          loading="lazy"
                          className="w-full h-full object-cover"
                          whileHover={{ scale: 1.02 }}
                          transition={{ duration: 0.7, ease: [0.22, 1, 0.36, 1] }}
                        />
                      </div>
                    </div>
                    <div className={`lg:w-1/2 w-full ${product.reverse ? "lg:order-1" : "lg:order-2"}`}>
                      <span className="text-amber-500 text-sm font-medium tracking-widest uppercase mb-4 block">
                        {product.index} / {product.categoryLabel}
                      </span>
                      <h3 className="text-4xl lg:text-5xl font-serif text-neutral-50 mb-6 text-balance">
                        {product.name}
                      </h3>
                      <p className="text-base lg:text-lg max-w-[52ch] text-pretty text-neutral-400 mb-8 leading-relaxed">
                        {product.cardDescription}
                      </p>
                      {product.tech.length > 0 && (
                        <div className="flex flex-wrap gap-2">
                          {product.tech.map((tech) => (
                            <motion.span
                              key={tech}
                              className="px-3 py-1 bg-neutral-900 ring-1 ring-white/10 rounded-full text-xs text-neutral-400"
                              whileHover={{ y: -2, boxShadow: "0 0 0 1px rgba(245, 158, 11, 0.3)" }}
                              transition={{ duration: 0.2 }}
                            >
                              {tech}
                            </motion.span>
                          ))}
                        </div>
                      )}
                      {product.publicUrl && product.publicUrl !== "#" && (
                        <div className="flex flex-wrap items-center gap-6 mt-8">
                          <a
                            href={product.publicUrl}
                            target="_blank"
                            rel="noreferrer noopener"
                            className={cn(
                              "inline-flex items-center gap-2 text-sm font-medium text-neutral-400 hover:text-amber-500",
                              transitionClass,
                            )}
                          >
                            Ver demo ao vivo
                            <ExternalLink className="size-4" aria-hidden="true" />
                          </a>
                        </div>
                      )}
                    </div>
                  </div>
                </article>
              </ScrollReveal>
            ))}
          </div>
        </div>
      </section>

      <section id="stack" className="scroll-mt-20 mx-auto max-w-7xl px-6 py-28">
        <div className="grid lg:grid-cols-4 gap-12">
          <ScrollReveal className="lg:col-span-1">
            <span className="block text-xs tracking-[0.2em] uppercase text-amber-500 mb-4">
              Tech Stack
            </span>
            <h2 className="font-serif text-3xl text-neutral-50 text-balance">
              Ferramentas modernas para problemas complexos.
            </h2>
          </ScrollReveal>
          <StaggerChildren className="lg:col-span-3 grid grid-cols-1 md:grid-cols-3 gap-12">
            {STACK_GROUPS.map((group) => (
              <StaggerItem key={group.title}>
                <h3 className="text-neutral-50 text-sm font-medium uppercase tracking-widest mb-5">
                  {group.title}
                </h3>
                <ul className="text-sm text-neutral-500 space-y-3">
                  {group.items.map((item) => (
                    <motion.li
                      key={item}
                      className={cn("cursor-default", transitionClass)}
                      whileHover={{ x: 4, color: "rgb(212 212 212)" }}
                      transition={{ duration: 0.2 }}
                    >
                      {item}
                    </motion.li>
                  ))}
                </ul>
              </StaggerItem>
            ))}
          </StaggerChildren>
        </div>
      </section>
    </PageShell>
  );
}
