"use client";

import { motion } from "framer-motion";
import { Bath, BedDouble, Globe, Home, Link2, MapPin, Search, Users, Zap } from "lucide-react";

/* ───────────────────────── Mockups ───────────────────────── */

const SAMPLE_PROPERTIES = [
  { title: "Casa com piscina", place: "Centro", price: "R$ 680 mil", beds: 3, baths: 2, hue: "from-sky-500/70 to-indigo-600/70" },
  { title: "Apartamento 2 quartos", place: "Aldeota", price: "R$ 2.400/mês", beds: 2, baths: 1, hue: "from-violet-500/70 to-fuchsia-600/70" },
  { title: "Terreno 360 m²", place: "Bairro Novo", price: "R$ 95 mil", beds: 0, baths: 0, hue: "from-emerald-500/70 to-teal-600/70" },
];

function PropertyCard({ p, compact = false }: { p: (typeof SAMPLE_PROPERTIES)[number]; compact?: boolean }) {
  return (
    <div className="overflow-hidden rounded-xl border border-white/10 bg-[#0F1526]">
      <div className={`relative bg-gradient-to-br ${p.hue} ${compact ? "h-16" : "h-24"}`}>
        <Home className="absolute bottom-2 right-2 h-5 w-5 text-white/60" />
      </div>
      <div className="space-y-1 p-2.5">
        <p className="truncate text-[11px] font-semibold text-white">{p.title}</p>
        <p className="flex items-center gap-1 text-[10px] text-white/50">
          <MapPin className="h-3 w-3" /> {p.place}
        </p>
        <div className="flex items-center justify-between pt-1">
          <span className="text-[11px] font-bold text-[#7DD3FC]">{p.price}</span>
          {p.beds > 0 && (
            <span className="flex items-center gap-1.5 text-[10px] text-white/50">
              <BedDouble className="h-3 w-3" /> {p.beds}
              <Bath className="h-3 w-3" /> {p.baths}
            </span>
          )}
        </div>
      </div>
    </div>
  );
}

export function BrowserMockup() {
  return (
    <div className="relative">
      <div className="absolute -inset-6 rounded-[2rem] bg-gradient-to-tr from-[#0EA5E9]/30 via-[#7C3AED]/25 to-transparent blur-3xl" />
      <div className="relative overflow-hidden rounded-2xl border border-white/10 bg-[#0A0F1E] shadow-2xl">
        <div className="flex items-center gap-2 border-b border-white/10 px-4 py-3">
          <span className="h-2.5 w-2.5 rounded-full bg-red-400/70" />
          <span className="h-2.5 w-2.5 rounded-full bg-yellow-400/70" />
          <span className="h-2.5 w-2.5 rounded-full bg-green-400/70" />
          <div className="ml-3 flex flex-1 items-center gap-2 rounded-md bg-white/5 px-3 py-1 text-[11px] text-white/50">
            <Globe className="h-3 w-3" /> www.suaimobiliaria.com.br
          </div>
        </div>
        <div className="space-y-4 p-4 sm:p-5">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-sm font-bold text-white">Sua Imobiliária</p>
              <p className="text-[11px] text-white/50">CRECI 00000-J · 24 imóveis disponíveis</p>
            </div>
            <span className="rounded-full bg-[#22C55E] px-3 py-1 text-[11px] font-semibold text-white">WhatsApp</span>
          </div>
          <div className="flex items-center gap-2 rounded-lg border border-white/10 bg-white/5 px-3 py-2 text-[11px] text-white/40">
            <Search className="h-3.5 w-3.5" /> Buscar por bairro, tipo ou valor…
          </div>
          <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
            {SAMPLE_PROPERTIES.map((p, i) => (
              <div key={p.title} className={i === 2 ? "hidden sm:block" : ""}>
                <PropertyCard p={p} />
              </div>
            ))}
          </div>
        </div>
      </div>

      <motion.div
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.9, duration: 0.6 }}
        className="absolute -bottom-6 -left-4 hidden w-56 rounded-xl border border-white/10 bg-[#111A2E]/95 p-3 shadow-2xl backdrop-blur sm:block"
      >
        <div className="flex items-center gap-2">
          <span className="grid h-8 w-8 place-items-center rounded-full bg-[#22C55E]/20 text-[#4ADE80]">
            <Users className="h-4 w-4" />
          </span>
          <div>
            <p className="text-xs font-semibold text-white">Novo lead</p>
            <p className="text-[10px] text-white/50">Interesse: Casa com piscina</p>
          </div>
        </div>
      </motion.div>

      <motion.div
        initial={{ opacity: 0, y: -20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 1.1, duration: 0.6 }}
        className="absolute -right-3 -top-5 hidden rounded-xl border border-white/10 bg-[#111A2E]/95 px-3 py-2 shadow-2xl backdrop-blur sm:block"
      >
        <p className="flex items-center gap-1.5 text-xs font-semibold text-white">
          <Zap className="h-3.5 w-3.5 text-[#FACC15]" /> Imóvel publicado
        </p>
      </motion.div>
    </div>
  );
}

export function PhoneMockup() {
  return (
    <div className="relative mx-auto w-[260px]">
      <div className="absolute -inset-8 rounded-full bg-[#22C55E]/20 blur-3xl" />
      <div className="relative rounded-[2.2rem] border border-white/15 bg-[#0A0F1E] p-2.5 shadow-2xl">
        <div className="overflow-hidden rounded-[1.8rem] bg-[#0B141A]">
          <div className="flex items-center gap-2 bg-[#1F2C34] px-4 py-3">
            <span className="grid h-7 w-7 place-items-center rounded-full bg-[#0EA5E9] text-[10px] font-bold text-white">CL</span>
            <div>
              <p className="text-xs font-semibold text-white">Cliente</p>
              <p className="text-[10px] text-white/50">online</p>
            </div>
          </div>
          <div className="space-y-3 p-3">
            <div className="ml-auto w-[85%] rounded-lg rounded-tr-none bg-[#005C4B] p-2">
              <p className="text-[11px] text-white">Separei estas opções pra você 👇</p>
              <div className="mt-2 overflow-hidden rounded-md bg-[#0F1526]">
                <div className="h-20 bg-gradient-to-br from-sky-500/70 to-indigo-600/70" />
                <div className="p-2">
                  <p className="text-[10px] font-semibold text-white">Casa com piscina · R$ 680 mil</p>
                  <p className="flex items-center gap-1 text-[9px] text-[#7DD3FC]">
                    <Link2 className="h-2.5 w-2.5" /> suaimobiliaria.com.br/casa-com-piscina
                  </p>
                </div>
              </div>
            </div>
            <div className="w-[70%] rounded-lg rounded-tl-none bg-[#1F2C34] p-2">
              <p className="text-[11px] text-white">Adorei! Dá pra visitar amanhã?</p>
            </div>
            <div className="ml-auto w-[55%] rounded-lg rounded-tr-none bg-[#005C4B] p-2">
              <p className="text-[11px] text-white">Claro! 10h fica bom? ✅</p>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

export function LeadsMockup() {
  const leads = [
    { name: "Mariana S.", interest: "Apartamento 2 quartos", tag: "Novo", color: "bg-[#0EA5E9]/20 text-[#7DD3FC]" },
    { name: "Rafael O.", interest: "Casa com piscina", tag: "Visita", color: "bg-[#A855F7]/20 text-[#D8B4FE]" },
    { name: "Juliana P.", interest: "Terreno 360 m²", tag: "Proposta", color: "bg-[#22C55E]/20 text-[#86EFAC]" },
    { name: "Carlos M.", interest: "Sala comercial", tag: "Novo", color: "bg-[#0EA5E9]/20 text-[#7DD3FC]" },
  ];
  return (
    <div className="relative">
      <div className="absolute -inset-6 rounded-[2rem] bg-[#7C3AED]/25 blur-3xl" />
      <div className="relative rounded-2xl border border-white/10 bg-[#0A0F1E] p-5 shadow-2xl">
        <div className="mb-4 flex items-center justify-between">
          <p className="text-sm font-bold text-white">Leads</p>
          <span className="rounded-full bg-white/5 px-2.5 py-1 text-[11px] text-white/60">Esta semana</span>
        </div>
        <div className="mb-4 grid grid-cols-3 gap-2">
          {[
            ["Recebidos", "38"],
            ["Em visita", "12"],
            ["Propostas", "5"],
          ].map(([l, v]) => (
            <div key={l} className="rounded-lg bg-white/5 p-2.5">
              <p className="text-[10px] text-white/50">{l}</p>
              <p className="text-lg font-bold text-white">{v}</p>
            </div>
          ))}
        </div>
        <div className="space-y-2">
          {leads.map((l) => (
            <div key={l.name} className="flex items-center justify-between rounded-lg border border-white/5 bg-white/[0.03] px-3 py-2.5">
              <div className="flex items-center gap-2.5">
                <span className="grid h-7 w-7 place-items-center rounded-full bg-white/10 text-[10px] font-bold text-white">
                  {l.name[0]}
                </span>
                <div>
                  <p className="text-xs font-semibold text-white">{l.name}</p>
                  <p className="text-[10px] text-white/50">{l.interest}</p>
                </div>
              </div>
              <span className={`rounded-full px-2 py-0.5 text-[10px] font-semibold ${l.color}`}>{l.tag}</span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
