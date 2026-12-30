import React from "react";
import type { Metadata } from "next";
import Link from "next/link";
import {
  Dumbbell,
  CalendarDays,
  Utensils,
  ArrowRight,
  ArrowLeft,
  BrainCircuit,
  Triangle,
  Navigation,
  Car,
  ShieldCheck,
  Link2,
  Layers,
  Swords,
} from "lucide-react";

export const metadata: Metadata = {
  title: "Plataformas — FlowOS",
  description: "Todas as plataformas do ecossistema FGA OS / Triforce.",
};

interface PlatformCard {
  title: string;
  description: string;
  host: string;
  badge?: string;
  icon: React.ReactNode;
  themeColor: string;
  glowColor: string;
}

/** Plataformas do ecossistema FGA OS (subdomínios de `scripts/ci/unified-vercel.mjs`). */
const PLATFORMS: PlatformCard[] = [
  {
    title: "Triforce",
    description: "Planejamento, alinhamento e gestão de negócios: painel central do ecossistema FGA OS.",
    host: "triforce.fgaos.com.br",
    badge: "Core",
    icon: <Triangle className="w-6 h-6" />,
    themeColor: "from-amber-400 to-yellow-600",
    glowColor: "rgba(245, 158, 11, 0.25)",
  },
  {
    title: "Sentinela GPS",
    description: "Rastreamento veicular em tempo real, histórico de trajetos, cercas e alertas.",
    host: "sentinela.fgaos.com.br",
    icon: <Navigation className="w-6 h-6" />,
    themeColor: "from-emerald-400 to-teal-600",
    glowColor: "rgba(52, 211, 153, 0.22)",
  },
  {
    title: "FitFlow",
    description: "Gestão para academias e artes marciais: alunos, pagamentos, eventos e loja.",
    host: "fitflow.fgaos.com.br",
    icon: <Dumbbell className="w-6 h-6" />,
    themeColor: "from-red-500 to-orange-500",
    glowColor: "rgba(239, 68, 68, 0.22)",
  },
  {
    title: "Agenda OS",
    description: "Agendamento e gestão para barbearias e salões (BarberFlow).",
    host: "agenda.fgaos.com.br",
    icon: <CalendarDays className="w-6 h-6" />,
    themeColor: "from-cyan-400 to-blue-600",
    glowColor: "rgba(34, 211, 238, 0.22)",
  },
  {
    title: "GrillFlow",
    description: "PDV e gestão para restaurantes, churrascarias e hamburguerias.",
    host: "grillflow.fgaos.com.br",
    icon: <Utensils className="w-6 h-6" />,
    themeColor: "from-orange-500 to-amber-500",
    glowColor: "rgba(249, 115, 22, 0.22)",
  },
  {
    title: "AutoFlow",
    description: "Gestão de estoque, leads e vendas para revendas de veículos.",
    host: "autoflow.fgaos.com.br",
    icon: <Car className="w-6 h-6" />,
    themeColor: "from-sky-400 to-indigo-600",
    glowColor: "rgba(56, 189, 248, 0.22)",
  },
  {
    title: "ImobGrowth",
    description: "Infraestrutura de IA para imobiliárias e corretores: sites, leads e catálogo de imóveis.",
    host: "imobgrowthos.com.br",
    badge: "IA",
    icon: <BrainCircuit className="w-6 h-6" />,
    themeColor: "from-violet-500 to-fuchsia-600",
    glowColor: "rgba(139, 92, 246, 0.28)",
  },
  {
    title: "FightGrowth",
    description: "Infraestrutura de IA para academias de artes marciais: alunos, mensalidades e retenção.",
    host: "fightgrowth.fgaos.com.br",
    badge: "IA",
    icon: <Swords className="w-6 h-6" />,
    themeColor: "from-rose-600 to-red-700",
    glowColor: "rgba(225, 29, 72, 0.25)",
  },
  {
    title: "CorretorLink",
    description: "Link na bio e vitrine de imóveis para corretores captarem leads.",
    host: "corretorlink.fgaos.com.br",
    icon: <Link2 className="w-6 h-6" />,
    themeColor: "from-pink-500 to-rose-600",
    glowColor: "rgba(244, 63, 94, 0.22)",
  },
  {
    title: "FGA OS Admin",
    description: "Painel administrativo interno do ecossistema FGA OS.",
    host: "admin.fgaos.com.br",
    icon: <ShieldCheck className="w-6 h-6" />,
    themeColor: "from-slate-400 to-slate-600",
    glowColor: "rgba(148, 163, 184, 0.2)",
  },
];

export default function PlataformasPage() {
  return (
    <div className="min-h-screen bg-[#06070a] text-white font-sans antialiased relative overflow-hidden bg-grid py-20 px-6 md:px-12 lg:px-24">
      <div className="absolute top-[-10%] left-[-10%] w-[50%] h-[50%] rounded-full bg-blue-900/10 blur-[120px] pointer-events-none" />
      <div className="absolute bottom-[-10%] right-[-10%] w-[50%] h-[50%] rounded-full bg-red-900/10 blur-[120px] pointer-events-none" />

      <div className="max-w-7xl mx-auto relative z-10">
        <Link
          href="/"
          className="inline-flex items-center gap-2 mb-10 text-xs font-bold uppercase tracking-wider text-slate-400 hover:text-white transition-colors"
        >
          <ArrowLeft className="w-4 h-4" />
          <span>Voltar</span>
        </Link>

        <header className="flex items-center gap-4 mb-12">
          <div className="p-3 rounded-2xl bg-white/5 border border-white/10">
            <Layers className="w-6 h-6 text-amber-400" />
          </div>
          <div className="space-y-1">
            <h1 className="text-4xl md:text-5xl font-black tracking-tight">Plataformas</h1>
            <p className="text-sm text-slate-400 font-medium">
              Todas as plataformas do ecossistema FGA OS / Triforce.
            </p>
          </div>
        </header>

        <main className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          {PLATFORMS.map((p) => (
            <a
              key={p.host}
              href={`https://${p.host}`}
              target="_blank"
              rel="noopener noreferrer"
              className="group relative flex flex-col justify-between p-6 rounded-3xl bg-white/[0.02] border border-white/5 backdrop-blur-md hover:bg-white/[0.04] hover:border-white/15 transition-all duration-500 overflow-hidden transform hover:-translate-y-1"
              style={{ boxShadow: `0 0 40px -20px ${p.glowColor}` } as React.CSSProperties}
            >
              <div
                className="absolute inset-0 opacity-0 group-hover:opacity-100 transition-opacity duration-700 pointer-events-none"
                style={{ background: `radial-gradient(400px circle at 50% 100%, ${p.glowColor}, transparent 60%)` }}
              />
              <div className="space-y-4 relative z-10">
                <div className="flex items-center justify-between">
                  <div className={`p-3 rounded-2xl bg-gradient-to-br ${p.themeColor} text-black shadow-lg shadow-black/20`}>
                    {p.icon}
                  </div>
                  {p.badge && (
                    <span className="text-[10px] font-black uppercase tracking-widest px-2.5 py-1 rounded-md bg-white/10 border border-white/10 text-white">
                      {p.badge}
                    </span>
                  )}
                </div>
                <div className="space-y-2">
                  <h2 className="text-2xl font-black tracking-tight text-white">{p.title}</h2>
                  <p className="text-xs text-slate-400 leading-relaxed font-medium">{p.description}</p>
                </div>
              </div>
              <div className="mt-8 pt-4 border-t border-white/5 flex items-center justify-between text-xs font-bold uppercase tracking-wider text-slate-400 group-hover:text-white transition-colors relative z-10">
                <span>Abrir plataforma</span>
                <div className="flex items-center gap-2">
                  <span className="text-[10px] text-slate-500 lowercase font-mono">{p.host}</span>
                  <ArrowRight className="w-4 h-4 transform group-hover:translate-x-1 transition-transform" />
                </div>
              </div>
            </a>
          ))}
        </main>
      </div>
    </div>
  );
}
