"use client";

import { motion } from "motion/react";
import {
  CalendarDays,
  Flame,
  Hand,
  MapPin,
  MessageCircle,
  Star,
  Swords,
  Users,
} from "lucide-react";

import { Aurora } from "@/components/johntopteam/aurora";
import { SmoothScroll } from "@/components/johntopteam/smooth-scroll";
import {
  Counter,
  Pill,
  Reveal,
  TiltCard,
  WhatsappIcon,
  WordsUp,
} from "@/components/johntopteam/primitives";

const logoAsset = "/images/johntopteam/logo.png";

const WHATSAPP = `https://wa.me/5588998047355?text=${encodeURIComponent(
  "Olá! Quero saber mais sobre as aulas no CT John Top Team.",
)}`;
const INSTAGRAM = "https://instagram.com/ctjohntopteam";
const GOOGLE = "https://share.google/j0EzYpOgJUm2KWqTo";
const ADDRESS = "Rua Raimundo Lopes Souza, 331 - Violete, Itapipoca - CE, 62500-000";
const MAPS = `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(ADDRESS)}`;
const MAPS_EMBED =
  "https://www.google.com/maps?q=-3.4900687964842936,-39.57699622502729&z=19&t=k&output=embed";
const PHONE = "tel:+5588998047355";

const description =
  "Aulas de Jiu-Jitsu, Muay Thai e Boxe para todas as idades no CT John Top Team, em Itapipoca. Marque sua aula experimental pelo WhatsApp.";

type LinkItem = {
  href: string;
  label: string;
  hint: string;
  cover: string;
};

const links: LinkItem[] = [
  {
    href: WHATSAPP,
    cover: "/images/johntopteam/cover-whatsapp.jpg",
    label: "Falar no WhatsApp",
    hint: "Marque sua aula experimental",
  },
  {
    href: INSTAGRAM,
    cover: "/images/johntopteam/cover-instagram.jpg",
    label: "@ctjohntopteam",
    hint: "Acompanhe treinos e eventos",
  },
  {
    href: GOOGLE,
    cover: "/images/johntopteam/cover-google.jpg",
    label: "Avaliações no Google",
    hint: "Veja e deixe sua avaliação",
  },
];

const modalidades = [
  {
    icon: Swords,
    cover: "/images/johntopteam/mod-jiujitsu.jpg",
    nome: "Jiu-Jitsu",
    txt: "Turmas para infantil, juvenil, adulto e terceira idade.",
  },
  {
    icon: Flame,
    cover: "/images/johntopteam/mod-muaythai.jpg",
    nome: "Muay Thai",
    txt: "Várias turmas por faixa etária, de segunda a sábado.",
  },
  {
    icon: Hand,
    cover: "/images/johntopteam/mod-boxe.jpg",
    nome: "Boxe",
    txt: "Integrado às turmas mistas de Muay Thai + Boxe.",
  },
];

const dias = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"] as const;

export type Turma = "MT" | "JJ" | null;
export type GradeRow = { hora: string; turmas: Turma[] };

/** Grade estática de fallback, usada se a busca ao vivo no backend do FitFlow falhar. */
const FALLBACK_GRADE: GradeRow[] = [
  { hora: "07h", turmas: ["MT", null, "MT", null, "MT", null] },
  { hora: "12h", turmas: [null, "MT", null, "MT", null, null] },
  { hora: "16h", turmas: ["MT", null, "MT", null, "MT", null] },
  { hora: "17h", turmas: ["MT", null, "MT", null, "MT", "MT"] },
  { hora: "18h", turmas: ["MT", "JJ", "MT", "JJ", "MT", "JJ"] },
  { hora: "19h", turmas: ["MT", null, "MT", null, "MT", null] },
  { hora: "20h", turmas: ["MT", null, "MT", null, "MT", null] },
];

const jsonLd = {
  "@context": "https://schema.org",
  "@type": "ExerciseGym",
  name: "CT John Top Team",
  description,
  image: logoAsset,
  telephone: "+55 88 99804-7355",
  address: {
    "@type": "PostalAddress",
    streetAddress: "Rua Raimundo Lopes Souza, 331 - Violete",
    addressLocality: "Itapipoca",
    addressRegion: "CE",
    postalCode: "62500-000",
    addressCountry: "BR",
  },
  aggregateRating: { "@type": "AggregateRating", ratingValue: "4.3", reviewCount: "75" },
  openingHoursSpecification: [
    { "@type": "OpeningHoursSpecification", dayOfWeek: ["Monday", "Wednesday", "Friday"], opens: "07:00", closes: "21:00" },
    { "@type": "OpeningHoursSpecification", dayOfWeek: ["Tuesday", "Thursday"], opens: "12:00", closes: "19:00" },
    { "@type": "OpeningHoursSpecification", dayOfWeek: ["Saturday"], opens: "17:00", closes: "19:00" },
  ],
  sameAs: [INSTAGRAM],
};

export default function JohntopteamClientPage({
  grade = FALLBACK_GRADE,
}: {
  grade?: GradeRow[];
}) {
  return (
    <div className="theme-johntopteam min-h-screen bg-background text-foreground antialiased">
      <SmoothScroll>
        <Aurora />
        <script
          type="application/ld+json"
          dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
        />

        <main className="relative z-10 mx-auto w-full max-w-xl px-5 pb-32 pt-14 sm:pt-20">
          {/* ---------- Abertura ---------- */}
          <header className="text-center">
            <motion.div
              initial={{ opacity: 0, scale: 0.8, rotate: -8 }}
              animate={{ opacity: 1, scale: 1, rotate: 0 }}
              transition={{ duration: 1, ease: [0.22, 1, 0.36, 1] }}
              className="relative mx-auto h-32 w-32"
            >
              <motion.span
                aria-hidden
                className="absolute inset-[-18%] rounded-3xl blur-2xl"
                style={{ background: "var(--gradient-aurora)" }}
                animate={{ opacity: [0.4, 0.85, 0.4], scale: [1, 1.08, 1] }}
                transition={{ duration: 5, repeat: Infinity, ease: "easeInOut" }}
              />
              <motion.span
                aria-hidden
                className="absolute inset-[-8px] rounded-3xl border border-gold/40"
                animate={{ rotate: 360 }}
                transition={{ duration: 26, repeat: Infinity, ease: "linear" }}
                style={{ borderStyle: "dashed" }}
              />
              <div className="relative flex h-32 w-32 items-center justify-center rounded-3xl border border-gold/40 bg-card p-3">
                <img
                  src={logoAsset}
                  alt="Logo do CT John Top Team"
                  width={128}
                  height={128}
                  className="h-full w-full object-contain"
                />
              </div>
            </motion.div>

            <h1 className="mt-7 font-display text-3xl leading-tight text-foreground sm:text-4xl">
              <WordsUp text="Sua evolução começa no tatame." />
            </h1>

            <motion.p
              initial={{ opacity: 0, y: 14 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.7, duration: 0.7 }}
              className="mx-auto mt-4 max-w-md text-balance text-muted-foreground"
            >
              CT John Top Team, em Itapipoca. Jiu-Jitsu, Muay Thai e Boxe para todas as
              idades — {" "}
              <span className="text-gold">do infantil à terceira idade.</span>
            </motion.p>

            <motion.div
              initial={{ opacity: 0, y: 14 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.85, duration: 0.7 }}
              className="mt-7 flex flex-wrap items-center justify-center gap-x-6 gap-y-3 text-sm text-muted-foreground"
            >
              <span className="flex items-center gap-1.5">
                <Star className="h-4 w-4 fill-gold text-gold" />
                <strong className="text-foreground">
                  <Counter value={4.3} decimals={1} />
                </strong>{" "}
                no Google
              </span>
              <span className="flex items-center gap-1.5">
                <Users className="h-4 w-4 text-gold" />
                <strong className="text-foreground">
                  <Counter value={3} />
                </strong>{" "}
                modalidades
              </span>
              <span className="flex items-center gap-1.5">
                <MapPin className="h-4 w-4 text-gold" /> Itapipoca — CE
              </span>
            </motion.div>

            <motion.a
              href={WHATSAPP}
              target="_blank"
              rel="noopener noreferrer"
              initial={{ opacity: 0, y: 18 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 1, duration: 0.7 }}
              whileHover={{ scale: 1.03 }}
              whileTap={{ scale: 0.97 }}
              className="relative mt-8 inline-flex w-full items-center justify-center gap-2 overflow-hidden rounded-full bg-gold px-8 py-4 font-semibold text-primary-foreground shadow-[0_10px_40px_-12px_var(--gold)]"
            >
              <MessageCircle className="h-5 w-5" />
              Marcar aula experimental
              <motion.span
                aria-hidden
                className="absolute inset-y-0 w-24 -skew-x-12 bg-background/25"
                animate={{ x: ["-140%", "540%"] }}
                transition={{ duration: 2.6, repeat: Infinity, repeatDelay: 2.4, ease: "easeInOut" }}
              />
            </motion.a>
          </header>

          {/* ---------- Foto de ação ---------- */}
          <Reveal className="mt-10">
            <div className="relative h-56 overflow-hidden rounded-3xl border border-gold/20 sm:h-64">
              <img
                src="/images/johntopteam/hero-action.jpg"
                alt="Treino de Muay Thai no CT John Top Team"
                loading="eager"
                className="h-full w-full object-cover"
              />
              <span
                aria-hidden
                className="absolute inset-0 bg-gradient-to-t from-background via-background/10 to-transparent"
              />
              <span className="absolute bottom-4 left-5 font-display text-lg uppercase tracking-wide text-foreground">
                Treino real. Evolução real.
              </span>
            </div>
          </Reveal>

          {/* ---------- Links ---------- */}
          <section aria-label="Links principais" className="mt-14 space-y-3">
            {links.map((l, i) => (
              <Reveal key={l.label} delay={i * 0.06}>
                <TiltCard className="group h-full overflow-hidden">
                  <a
                    href={l.href}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="flex h-24 items-stretch sm:h-28"
                  >
                    <span className="relative w-24 shrink-0 overflow-hidden sm:w-28">
                      <motion.img
                        src={l.cover}
                        alt=""
                        aria-hidden
                        loading="lazy"
                        width={360}
                        height={360}
                        className="h-full w-full object-cover opacity-90 transition-transform duration-700 group-hover:scale-105"
                      />
                      <span
                        aria-hidden
                        className="absolute inset-0 bg-gradient-to-r from-transparent to-card/25"
                      />
                    </span>
                    <span className="flex flex-1 items-center gap-3 px-4">
                      <span className="min-w-0 flex-1">
                        <span className="block font-semibold text-foreground">{l.label}</span>
                        <span className="block truncate text-sm text-muted-foreground">{l.hint}</span>
                      </span>
                      <motion.span
                        aria-hidden
                        className="shrink-0 text-gold transition-transform duration-300 group-hover:translate-x-1"
                      >
                        →
                      </motion.span>
                    </span>
                  </a>
                </TiltCard>
              </Reveal>
            ))}
          </section>

          {/* ---------- Destaque ---------- */}
          <Reveal className="mt-14">
            <div className="relative overflow-hidden rounded-3xl border border-gold/25 bg-card/60 p-7 text-center backdrop-blur-md">
              <motion.span
                aria-hidden
                className="absolute inset-x-0 -top-24 h-40 blur-2xl"
                style={{ background: "var(--gradient-aurora)" }}
                animate={{ opacity: [0.3, 0.7, 0.3] }}
                transition={{ duration: 6, repeat: Infinity }}
              />
              <Users className="relative mx-auto h-7 w-7 text-gold" />
              <h2 className="relative mt-3 font-display text-2xl text-foreground">
                Aulas para todas as idades
              </h2>
              <p className="relative mt-3 text-sm text-muted-foreground">
                Do infantil à terceira idade, turmas separadas por faixa etária em Jiu-Jitsu e
                Muay Thai — de segunda a sábado.
              </p>
              <div className="relative mt-5 flex flex-wrap justify-center gap-2">
                <Pill>Infantil</Pill>
                <Pill>Juvenil</Pill>
                <Pill>Adulto</Pill>
                <Pill>Terceira idade</Pill>
              </div>
            </div>
          </Reveal>

          {/* ---------- Modalidades ---------- */}
          <section className="mt-14">
            <Reveal>
              <h2 className="text-center font-display text-2xl text-foreground sm:text-3xl">
                O que você treina aqui
              </h2>
              <p className="mt-2 text-center text-sm text-muted-foreground">
                Jiu-Jitsu, Muay Thai e Boxe com o professor John Herrison.
              </p>
            </Reveal>
            <div className="mt-7 grid grid-cols-1 gap-3 sm:grid-cols-3">
              {modalidades.map((m, i) => (
                <Reveal key={m.nome} delay={i * 0.08}>
                  <TiltCard className="group h-full overflow-hidden">
                    <div className="relative h-32 overflow-hidden">
                      <motion.img
                        src={m.cover}
                        alt={m.nome}
                        loading="lazy"
                        width={500}
                        height={430}
                        className="h-full w-full object-cover opacity-85 transition-[opacity,transform] duration-700 group-hover:scale-110 group-hover:opacity-100"
                      />
                      <span
                        aria-hidden
                        className="absolute inset-0 bg-gradient-to-t from-card via-card/30 to-transparent"
                      />
                      <span className="absolute bottom-2 left-3 flex h-8 w-8 items-center justify-center rounded-lg border border-gold/30 bg-background/60 text-gold backdrop-blur-sm">
                        <m.icon className="h-4 w-4" />
                      </span>
                    </div>
                    <div className="p-5">
                      <h3 className="font-semibold text-foreground">{m.nome}</h3>
                      <p className="mt-0.5 text-sm text-muted-foreground">{m.txt}</p>
                    </div>
                  </TiltCard>
                </Reveal>
              ))}
            </div>
          </section>

          {/* ---------- Grade de horários ---------- */}
          <section className="mt-14">
            <Reveal>
              <h2 className="text-center font-display text-2xl text-foreground sm:text-3xl">
                Grade de horários
              </h2>
              <p className="mt-2 text-center text-sm text-muted-foreground">
                Turmas ativas de segunda a sábado.
              </p>
            </Reveal>

            <Reveal delay={0.08}>
              <TiltCard className="mt-7 p-4">
                <div className="flex items-center justify-center gap-5 pb-4 text-xs text-muted-foreground">
                  <span className="flex items-center gap-1.5">
                    <span className="h-2.5 w-2.5 rounded-full bg-gold" /> Muay Thai
                  </span>
                  <span className="flex items-center gap-1.5">
                    <span className="h-2.5 w-2.5 rounded-full bg-royal" /> Jiu-Jitsu
                  </span>
                </div>
                <div className="no-scrollbar overflow-x-auto">
                  <table className="w-full min-w-[440px] border-collapse text-center text-xs">
                    <thead>
                      <tr>
                        <th className="w-14 pb-2 text-left text-[11px] font-medium text-muted-foreground">
                          Hora
                        </th>
                        {dias.map((d) => (
                          <th
                            key={d}
                            className="pb-2 text-[11px] font-medium text-muted-foreground"
                          >
                            {d}
                          </th>
                        ))}
                      </tr>
                    </thead>
                    <tbody>
                      {grade.map((row) => (
                        <tr key={row.hora} className="border-t border-gold/10">
                          <td className="py-2 text-left font-medium text-foreground">
                            {row.hora}
                          </td>
                          {row.turmas.map((t, i) => (
                            <td key={i} className="py-2">
                              {t ? (
                                <span
                                  className={
                                    t === "MT"
                                      ? "inline-flex h-6 w-9 items-center justify-center rounded-md bg-gold/15 font-semibold text-gold"
                                      : "inline-flex h-6 w-9 items-center justify-center rounded-md bg-royal/15 font-semibold text-royal"
                                  }
                                >
                                  {t}
                                </span>
                              ) : (
                                <span className="text-muted-foreground/30">—</span>
                              )}
                            </td>
                          ))}
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
                <p className="mt-4 flex items-center gap-2 border-t border-gold/10 pt-4 text-xs text-muted-foreground">
                  <CalendarDays className="h-3.5 w-3.5 shrink-0 text-gold" />
                  Boxe é treinado nas turmas mistas de Muay Thai — horário sob consulta no
                  WhatsApp.
                </p>
              </TiltCard>
            </Reveal>
          </section>

          {/* ---------- Mapa: apenas visualização, sem virar link ---------- */}
          <Reveal className="mt-14">
            <TiltCard className="overflow-hidden p-0">
              <iframe
                src={MAPS_EMBED}
                title="Localização do CT John Top Team no Google Maps"
                loading="lazy"
                className="h-48 w-full sm:h-56"
                style={{ border: 0 }}
              />
              <div className="px-5 py-4">
                <span className="block font-semibold text-foreground">Como chegar</span>
                <span className="block text-sm text-muted-foreground">
                  Rua Raimundo Lopes Souza, 331 — Violete, Itapipoca — CE
                </span>
              </div>
            </TiltCard>
          </Reveal>

          {/* ---------- Rodapé ---------- */}
          <Reveal className="mt-14">
            <footer className="rounded-3xl border border-gold/20 bg-card/40 p-7 text-center backdrop-blur-md">
              <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl border border-gold/30 bg-card p-1.5">
                <img
                  src={logoAsset}
                  alt=""
                  aria-hidden
                  width={56}
                  height={56}
                  className="h-full w-full object-contain opacity-90"
                />
              </div>
              <p className="mt-4 font-display text-xl text-foreground">CT John Top Team</p>
              <p className="mt-1 text-sm text-muted-foreground">
                Disciplina e evolução no Jiu-Jitsu, Muay Thai e Boxe.
              </p>
              <address className="mt-5 space-y-1 text-sm not-italic text-muted-foreground">
                <p>Rua Raimundo Lopes Souza, 331 — Violete</p>
                <p>Itapipoca — CE, 62500-000</p>
                <p>
                  <a href={PHONE} className="text-gold hover:underline">
                    (88) 99804-7355
                  </a>
                </p>
                <p>Segunda a sábado</p>
              </address>
              <a
                href={MAPS}
                target="_blank"
                rel="noopener noreferrer"
                className="mt-5 inline-flex items-center gap-2 rounded-full border border-gold/40 px-5 py-2.5 text-sm text-gold transition-colors hover:bg-gold/10"
              >
                <MapPin className="h-4 w-4" /> Traçar rota até o CT
              </a>
            </footer>
          </Reveal>
        </main>

        {/* ---------- WhatsApp flutuante ---------- */}
        <motion.a
          href={WHATSAPP}
          target="_blank"
          rel="noopener noreferrer"
          aria-label="Falar no WhatsApp"
          initial={{ opacity: 0, y: 30 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 1.4 }}
          whileHover={{ scale: 1.08 }}
          whileTap={{ scale: 0.94 }}
          className="fixed bottom-6 right-6 z-20 flex h-14 w-14 items-center justify-center rounded-full bg-gold text-primary-foreground shadow-[0_10px_30px_-8px_var(--gold)]"
        >
          <span
            aria-hidden
            className="absolute inset-0 animate-ping rounded-full bg-gold/40"
            style={{ animationDuration: "2.4s" }}
          />
          <WhatsappIcon className="relative h-7 w-7" />
        </motion.a>
      </SmoothScroll>
    </div>
  );
}
