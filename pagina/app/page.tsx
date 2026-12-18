import React from "react";
import Link from "next/link";
import {
  Dumbbell,
  Flame,
  CalendarDays,
  Utensils,
  TrendingUp,
  ArrowRight,
  Sparkles,
  Swords,
  Beef,
  Monitor,
  Smartphone,
  User,
  BrainCircuit,
  Globe,
  Building2,
  Layers,
} from "lucide-react";
import { IMOB_API_URL } from "@/lib/imobgrowth";

interface ClientSite {
  slug: string;
  name: string;
  host: string | null;
}

async function getJson<T>(path: string): Promise<T | null> {
  try {
    const res = await fetch(`${IMOB_API_URL}/api/imobgrowth/public${path}`, {
      next: { revalidate: 300 },
      signal: AbortSignal.timeout(4000),
    });
    return res.ok ? ((await res.json()) as T) : null;
  } catch {
    return null;
  }
}

/** Sites ativos de clientes ImobGrowth. Falha da API = lista vazia. */
async function fetchClientSites(): Promise<ClientSite[]> {
  const all = await getJson<{ sites?: ClientSite[] }>("/sites");
  if (Array.isArray(all?.sites)) return all.sites;
  // Fallback enquanto o backend novo não está no ar: só clientes com domínio próprio.
  const legacy = await getJson<{ domains?: { host: string; slug: string }[] }>("/domains");
  return (legacy?.domains ?? []).map((d) => ({ slug: d.slug, name: d.host, host: d.host }));
}

interface RouteCard {
  title: string;
  description: string;
  path: string;
  category: "fitness" | "food" | "services";
  badge?: string;
  icon: React.ReactNode;
  themeColor: string;
  glowColor: string;
}

const ROUTES: RouteCard[] = [
  {
    title: "Plataformas",
    description: "Todas as plataformas do ecossistema FGA OS / Triforce: Triforce, Sentinela GPS, FitFlow, Agenda OS, GrillFlow, AutoFlow, ImobGrowth e mais.",
    path: "/plataformas",
    category: "services",
    badge: "Novo",
    icon: <Layers className="w-6 h-6" />,
    themeColor: "from-amber-400 to-yellow-600",
    glowColor: "rgba(245, 158, 11, 0.25)"
  },
  {
    title: "Infraestrutura de IA — ImobGrowth",
    description: "Plataforma de IA para imobiliárias: nossos sites, os sites dos clientes (imobiliárias e corretores), planos, produtos e app Android em um só lugar.",
    path: "/imobgrowth",
    category: "services",
    badge: "IA",
    icon: <BrainCircuit className="w-6 h-6" />,
    themeColor: "from-violet-500 to-fuchsia-600",
    glowColor: "rgba(139, 92, 246, 0.28)"
  },
  {
    title: "Sites ImobGrowth",
    description: "Site para imobiliária e corretor com catálogo de imóveis, captação de leads e WhatsApp. Veja o produto e como os sites dos clientes funcionam.",
    path: "/imobgrowth/produtos/sites",
    category: "services",
    badge: "Novo",
    icon: <Globe className="w-6 h-6" />,
    themeColor: "from-fuchsia-500 to-pink-600",
    glowColor: "rgba(217, 70, 239, 0.24)"
  },
  {
    title: "Baixar apps — FGA OS",
    description: "Todos os APKs Android disponíveis para download (ImobGrowth, Sentinela GPS e demais apps FGA), sempre na última versão publicada.",
    path: "/baixar",
    category: "services",
    badge: "Downloads",
    icon: <Smartphone className="w-6 h-6" />,
    themeColor: "from-orange-400 to-orange-600",
    glowColor: "rgba(249, 115, 22, 0.25)"
  },
  {
    title: "Gabriel Santos — Hub",
    description: "Hub pessoal editorial e portfólio de SaaS (Fightflow, Corretor Link e Auflow) com animações Framer Motion, stack técnica e formulário de contato.",
    path: "/gabrielsantos",
    category: "services",
    badge: "Novo",
    icon: <User className="w-6 h-6" />,
    themeColor: "from-amber-400 to-amber-600",
    glowColor: "rgba(245, 158, 11, 0.22)"
  },
  {
    title: "Vortex Lab",
    description: "Academia híbrida de alta performance 24/7. Musculação de elite e artes marciais com design ultra moderno, efeitos luminosos e fluidez.",
    path: "/vortex",
    category: "fitness",
    badge: "Novo",
    icon: <Flame className="w-6 h-6" />,
    themeColor: "from-red-500 via-orange-500 to-yellow-500",
    glowColor: "rgba(239, 68, 68, 0.25)"
  },
  {
    title: "Academia Forja",
    description: "Espaço de 2.400m² focado em musculação de elite, Cross, Boxe e Cycle. Estilo industrial marcante, grids e periodização técnica.",
    path: "/forja",
    category: "fitness",
    icon: <Dumbbell className="w-6 h-6" />,
    themeColor: "from-amber-400 to-yellow-500",
    glowColor: "rgba(245, 158, 11, 0.15)"
  },
  {
    title: "Dojo Honra",
    description: "Template premium voltado para artes marciais (Muay Thai e Jiu-Jitsu). Design imersivo focado na disciplina, força e tradição do combate.",
    path: "/honra",
    category: "fitness",
    icon: <Swords className="w-6 h-6" />,
    themeColor: "from-red-600 to-rose-700",
    glowColor: "rgba(220, 38, 38, 0.18)"
  },
  {
    title: "Crush Burger",
    description: "Cardápio digital interativo e mobile-first. Seleção de burgers artesanais grelhados no fogo com carrinho integrado e pedido via WhatsApp.",
    path: "/crush-burger",
    category: "food",
    icon: <Utensils className="w-6 h-6" />,
    themeColor: "from-orange-500 to-amber-500",
    glowColor: "rgba(249, 115, 22, 0.15)"
  },
  {
    title: "Barraca O Miraíma",
    description: "Página institucional da churrascaria em Itapipoca-CE. +28 anos na Praça da Prefeitura com churrasco na brasa, baião, delivery e animações imersivas.",
    path: "/miraima",
    category: "food",
    badge: "Novo",
    icon: <Beef className="w-6 h-6" />,
    themeColor: "from-amber-500 to-orange-600",
    glowColor: "rgba(245, 158, 11, 0.2)"
  },
  {
    title: "Churrascaria O Riva",
    description: "Página institucional da churrascaria na Praça da Prefeitura, Itapipoca-CE. Carne na brasa, salão ventilado, take away e entrega via WhatsApp.",
    path: "/riva",
    category: "food",
    badge: "Novo",
    icon: <Flame className="w-6 h-6" />,
    themeColor: "from-red-600 to-amber-500",
    glowColor: "rgba(220, 38, 38, 0.2)"
  },
  {
    title: "BarberFlow Agenda",
    description: "Sistema completo de agendamento para barbearia com ranking de profissionais, escolha de serviços e visualização inteligente de horários.",
    path: "/agenda",
    category: "services",
    icon: <CalendarDays className="w-6 h-6" />,
    themeColor: "from-cyan-400 to-blue-600",
    glowColor: "rgba(34, 211, 238, 0.15)"
  },
  {
    title: "Academia Flow",
    description: "Portal administrativo e agendamento esportivo unificado do ecossistema FlowOS.",
    path: "/academia",
    category: "fitness",
    icon: <TrendingUp className="w-6 h-6" />,
    themeColor: "from-emerald-400 to-teal-600",
    glowColor: "rgba(52, 211, 153, 0.15)"
  },
  {
    title: "OPEN ITAPIPOCA",
    description: "Landing page e painel de inscrição para campeonatos de Jiu-Jitsu. Design dark agressivo, interações imersivas e contagem regressiva ativa.",
    path: "/on-itapipoca",
    category: "fitness",
    badge: "Novo",
    icon: <Swords className="w-6 h-6" />,
    themeColor: "from-red-700 to-amber-600",
    glowColor: "rgba(185, 28, 28, 0.22)"
  },
  {
    title: "CT TV Patrocínios",
    description: "Tela full-screen para TV do CT de artes marciais: loop de patrocinadores, grade de treinos do dia, relógio ao vivo e QR do Instagram.",
    path: "/ct-patrocinios",
    category: "fitness",
    badge: "Novo",
    icon: <Monitor className="w-6 h-6" />,
    themeColor: "from-amber-400 to-red-600",
    glowColor: "rgba(245, 158, 11, 0.2)"
  },
  {
    title: "JOHNTOP TEAM — Download",
    description: "Página de download do app do CT JOHNTOP TEAM. APK Android publicado automaticamente a cada build pelo run.sh.",
    path: "/app-download",
    category: "fitness",
    badge: "Novo",
    icon: <Smartphone className="w-6 h-6" />,
    themeColor: "from-red-600 to-amber-500",
    glowColor: "rgba(220, 38, 38, 0.22)"
  }
];

export default async function PortalPage() {
  const clientSites = await fetchClientSites();
  return (
    <div className="min-h-screen bg-[#06070a] text-white font-sans antialiased relative overflow-hidden bg-grid py-20 px-6 md:px-12 lg:px-24">
      {/* Background Gradients */}
      <div className="absolute top-[-10%] left-[-10%] w-[50%] h-[50%] rounded-full bg-blue-900/10 blur-[120px] pointer-events-none" />
      <div className="absolute bottom-[-10%] right-[-10%] w-[50%] h-[50%] rounded-full bg-red-900/10 blur-[120px] pointer-events-none" />

      <div className="max-w-7xl mx-auto relative z-10">

        {/* Header / Intro */}
        <header className="text-center max-w-3xl mx-auto mb-20 space-y-4">
          <div className="inline-flex items-center gap-2 px-3 py-1.5 rounded-full bg-white/5 border border-white/10 backdrop-blur-md mb-2">
            <Sparkles className="w-4 h-4 text-amber-400 animate-pulse" />
            <span className="text-[10px] font-black uppercase tracking-wider text-slate-300">
              FlowOS Showcase
            </span>
          </div>

          <h1 className="text-4xl md:text-6xl font-black tracking-tight leading-none bg-gradient-to-b from-white to-slate-400 bg-clip-text text-transparent">
            Nossas Interfaces <br />& Demonstrações
          </h1>

          <p className="text-sm md:text-base text-slate-400 font-medium max-w-xl mx-auto leading-relaxed">
            Selecione uma das demonstrações ativas abaixo para interagir com os templates e sistemas integrados no ecossistema FlowOS.
          </p>

          <div className="pt-3">
            <Link
              href="/bio"
              className="inline-flex items-center gap-2.5 rounded-full bg-gradient-to-r from-violet-600 to-amber-500 px-7 py-3.5 text-sm font-black uppercase tracking-wider text-white shadow-xl shadow-violet-900/30 transition hover:brightness-110"
            >
              <Sparkles className="w-4 h-4" />
              <span>Ir para BioSites</span>
              <ArrowRight className="w-4 h-4" />
            </Link>
          </div>
        </header>

        {/* Categories / Grid */}
        <main className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          {ROUTES.map((route) => (
            <Link
              key={route.path}
              href={route.path}
              className="group relative flex flex-col justify-between p-6 rounded-3xl bg-white/[0.02] border border-white/5 backdrop-blur-md hover:bg-white/[0.04] hover:border-white/15 transition-all duration-500 overflow-hidden shadow-2xl hover:shadow-[0_20px_50px_rgba(0,0,0,0.5)] transform hover:-translate-y-1"
              style={{
                /* Efeito de Glow dinâmico no Hover */
                boxShadow: `0 0 40px -20px ${route.glowColor}`
              } as React.CSSProperties}
            >
              {/* Card Inner Glow Effect on Hover */}
              <div
                className="absolute inset-0 opacity-0 group-hover:opacity-100 transition-opacity duration-750 pointer-events-none"
                style={{
                  background: `radial-gradient(400px circle at 50% 100%, ${route.glowColor}, transparent 60%)`
                }}
              />

              <div className="space-y-4 relative z-10">
                {/* Icon & Badge Header */}
                <div className="flex items-center justify-between">
                  <div className={`p-3 rounded-2xl bg-gradient-to-br ${route.themeColor} text-black font-bold flex items-center justify-center shadow-lg shadow-black/20`}>
                    {route.icon}
                  </div>

                  {route.badge && (
                    <span className="text-[10px] font-black uppercase tracking-widest px-2.5 py-1 rounded-md bg-white/10 border border-white/10 text-white animate-pulse">
                      {route.badge}
                    </span>
                  )}
                </div>

                {/* Title & Description */}
                <div className="space-y-2">
                  <h3 className="text-2xl font-black tracking-tight text-white group-hover:text-transparent group-hover:bg-clip-text group-hover:bg-gradient-to-r group-hover:from-white group-hover:to-slate-300 transition-all duration-300">
                    {route.title}
                  </h3>
                  <p className="text-xs text-slate-400 leading-relaxed font-medium">
                    {route.description}
                  </p>
                </div>
              </div>

              {/* Action Link Footer */}
              <div className="mt-8 pt-4 border-t border-white/5 flex items-center justify-between text-xs font-bold uppercase tracking-wider text-slate-400 group-hover:text-white transition-colors relative z-10">
                <span>Explorar Rota</span>
                <div className="flex items-center gap-2">
                  <span className="text-[10px] text-slate-500 lowercase font-mono">
                    {route.path}
                  </span>
                  <ArrowRight className="w-4 h-4 transform group-hover:translate-x-1 transition-transform" />
                </div>
              </div>
            </Link>
          ))}
        </main>

        {/* Sites de clientes ImobGrowth */}
        {clientSites.length > 0 && (
          <section className="mt-20 space-y-6">
            <div className="space-y-1">
              <h2 className="text-2xl font-black tracking-tight text-white">Sites de clientes — ImobGrowth</h2>
              <p className="text-xs text-slate-400 font-medium">
                Sites de imobiliárias e corretores ativos na plataforma.
              </p>
            </div>
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
              {clientSites.map((site) => (
                <Link
                  key={site.slug}
                  href={`/imoveis/${encodeURIComponent(site.slug)}`}
                  className="group flex items-center gap-4 p-5 rounded-3xl bg-white/[0.02] border border-white/5 backdrop-blur-md hover:bg-white/[0.04] hover:border-white/15 transition-all duration-300 hover:-translate-y-1"
                >
                  <div className="p-3 rounded-2xl bg-gradient-to-br from-violet-500 to-fuchsia-600 text-black shadow-lg shadow-black/20">
                    <Building2 className="w-5 h-5" />
                  </div>
                  <div className="min-w-0 flex-1">
                    <p className="text-base font-black text-white truncate">{site.name}</p>
                    <p className="text-[10px] text-slate-500 font-mono truncate">{site.host ?? `/imoveis/${site.slug}`}</p>
                  </div>
                  <ArrowRight className="w-4 h-4 text-slate-400 transform group-hover:translate-x-1 transition-transform" />
                </Link>
              ))}
            </div>
          </section>
        )}

        {/* Footer */}
        <footer className="text-center mt-20 text-[10px] uppercase tracking-widest text-slate-600 border-t border-white/5 pt-8 font-black">
          FlowOS — Todos os direitos reservados.
        </footer>
      </div>
    </div>
  );
}
