import { useMemo } from "react";
import { Link } from "wouter";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { useAcademiaOverview } from "@/components/academia/useAcademiaOverview";
import { useMembersOverview } from "@/components/members/useMembersOverview";
import {
  Users,
  Dumbbell,
  Layers,
  ChevronRight,
  Loader2,
  Bot,
  Calendar,
  PlayCircle,
  Globe,
  Trophy,
  MessageSquare,
} from "lucide-react";

export function AcademiaOverview() {
  const { token } = useAuth();
  const { myCT, betaFlags } = useCt();
  const overview = useAcademiaOverview(token);
  const membersOverview = useMembersOverview(token);

  const siteEnabled = betaFlags?.siteEnabled ?? false;
  const eventsEnabled = betaFlags?.eventsEnabled ?? false;

  const tutorials = useQuery(api.tutorials.listAdmin, token && siteEnabled ? { token } : "skip");

  const testimonials = useQuery(
    api.testimonials.listByCT,
    token && siteEnabled ? { token } : "skip",
  );

  const vzapsConfig = useQuery(api.cts.getVzapsConfig, token ? { token } : "skip");

  const logs = useQuery(
    api.notifications.listBillingReminderLogs,
    token ? { token, limit: 100 } : "skip",
  );

  const vzapsEnabled = vzapsConfig?.vzapsEnabled ?? false;

  const whatsappTodayCount = useMemo(() => {
    if (!logs) return 0;
    const now = new Date();
    const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
    return logs.filter((l: any) => l.createdAt >= startOfToday && l.whatsappSent === true).length;
  }, [logs]);

  const galleryPhotos = useMemo(() => {
    if (!myCT?.landingPage?.gallery) return 0;
    const gallery = myCT.landingPage.gallery as any;
    if (Array.isArray(gallery)) {
      return gallery.length;
    }
    if (gallery && typeof gallery === "object" && Array.isArray(gallery.items)) {
      return gallery.items.length;
    }
    return 0;
  }, [myCT]);

  const heroTitle = myCT?.landingPage?.hero?.title;
  const heroImage =
    myCT?.landingPage?.hero?.backgroundImage || myCT?.landingPage?.hero?.backgroundImageId;

  const pendingTestimonials = useMemo(() => {
    if (!testimonials) return 0;
    return testimonials.filter((t: any) => t.status === "pending").length;
  }, [testimonials]);

  const approvedTestimonials = useMemo(() => {
    if (!testimonials) return 0;
    return testimonials.filter((t: any) => t.status === "approved").length;
  }, [testimonials]);

  const isPageLoading = overview.isLoading || (token && membersOverview.isLoading);

  if (isPageLoading) {
    return (
      <div className="flex flex-col items-center justify-center py-20 gap-4">
        <Loader2 className="w-12 h-12 text-[#FF6D00] animate-spin" />
        <p className="text-sm text-white/50 font-medium">Carregando portal da academia...</p>
      </div>
    );
  }

  const membersCount = membersOverview.total;
  const classesCount = overview.summary.activeTurmas;
  const modalitiesCount = overview.summary.totalModalities;

  return (
    <div className="relative w-full flex flex-col gap-6">
      {/* Stats Grid */}
      <div className="grid grid-cols-3 gap-3 w-full relative z-10">
        {/* Members Stat */}
        <Link href="/membros" className="block">
          <div className="backdrop-blur-[8px] bg-white/[0.02] border border-white/[0.06] rounded-[20px] p-4 flex flex-col items-center justify-center cursor-pointer hover:bg-white/[0.05] hover:border-white/[0.1] transition-all duration-300">
            <div className="p-2.5 rounded-full bg-[#FF6D00]/[0.1] flex items-center justify-center text-[#FF6D00] shrink-0">
              <Users className="w-5 h-5" />
            </div>
            <span className="mt-2.5 text-xl md:text-2xl font-bold text-white leading-none">
              {membersCount}
            </span>
            <span className="mt-1.5 text-[10px] font-medium text-white/40 truncate w-full text-center">
              Membros
            </span>
          </div>
        </Link>

        {/* Classes Stat */}
        <Link href="/academia/turmas" className="block">
          <div className="backdrop-blur-[8px] bg-white/[0.02] border border-white/[0.06] rounded-[20px] p-4 flex flex-col items-center justify-center cursor-pointer hover:bg-white/[0.05] hover:border-white/[0.1] transition-all duration-300">
            <div className="p-2.5 rounded-full bg-green-400/[0.1] flex items-center justify-center text-green-400 shrink-0">
              <Dumbbell className="w-5 h-5" />
            </div>
            <span className="mt-2.5 text-xl md:text-2xl font-bold text-white leading-none">
              {classesCount}
            </span>
            <span className="mt-1.5 text-[10px] font-medium text-white/40 truncate w-full text-center">
              Turmas
            </span>
          </div>
        </Link>

        {/* Modalities Stat */}
        <Link href="/academia/modalidades" className="block">
          <div className="backdrop-blur-[8px] bg-white/[0.02] border border-white/[0.06] rounded-[20px] p-4 flex flex-col items-center justify-center cursor-pointer hover:bg-white/[0.05] hover:border-white/[0.1] transition-all duration-300">
            <div className="p-2.5 rounded-full bg-amber-400/[0.1] flex items-center justify-center text-amber-400 shrink-0">
              <Layers className="w-5 h-5" />
            </div>
            <span className="mt-2.5 text-xl md:text-2xl font-bold text-white leading-none">
              {modalitiesCount}
            </span>
            <span className="mt-1.5 text-[10px] font-medium text-white/40 truncate w-full text-center">
              Modalidades
            </span>
          </div>
        </Link>
      </div>

      {/* Gerenciamento Section */}
      <div className="space-y-4 relative z-10">
        <h3 className="text-white/50 text-[11px] font-bold tracking-[0.08em] uppercase">
          GERENCIAMENTO
        </h3>

        <div className="flex flex-col gap-3.5">
          {/* Membros e Alunos */}
          <Link href="/membros" className="block w-full">
            <div className="w-full backdrop-blur-[12px] bg-white/[0.03] border border-white/[0.08] hover:bg-white/[0.06] hover:border-white/[0.12] transition-all duration-300 rounded-[24px] p-5 flex items-center justify-between group cursor-pointer">
              <div className="flex items-center gap-4 min-w-0">
                <div className="p-3 rounded-full bg-[#FF6D00]/[0.1] text-[#FF6D00] shrink-0">
                  <Users className="w-6 h-6" />
                </div>
                <div className="min-w-0">
                  <span className="font-bold text-white text-base leading-snug block">
                    Membros e Alunos
                  </span>
                  <span className="text-xs text-white/50 block mt-1 leading-normal truncate">
                    Gerencie perfis, matrículas e pagamentos
                  </span>
                </div>
              </div>
              <div className="p-1.5 rounded-full bg-white/[0.03] border border-white/[0.05] text-white/50 group-hover:text-white/80 group-hover:bg-white/[0.08] transition-all shrink-0">
                <ChevronRight className="w-5 h-5" />
              </div>
            </div>
          </Link>

          {/* Turmas e Horários */}
          <Link href="/academia/turmas" className="block w-full">
            <div className="w-full backdrop-blur-[12px] bg-white/[0.03] border border-white/[0.08] hover:bg-white/[0.06] hover:border-white/[0.12] transition-all duration-300 rounded-[24px] p-5 flex items-center justify-between group cursor-pointer">
              <div className="flex items-center gap-4 min-w-0">
                <div className="p-3 rounded-full bg-green-400/[0.1] text-green-400 shrink-0">
                  <Dumbbell className="w-6 h-6" />
                </div>
                <div className="min-w-0">
                  <span className="font-bold text-white text-base leading-snug block">
                    Turmas e Horários
                  </span>
                  <span className="text-xs text-white/50 block mt-1 leading-normal truncate">
                    Gerencie turmas, horários e modalidades
                  </span>
                </div>
              </div>
              <div className="p-1.5 rounded-full bg-white/[0.03] border border-white/[0.05] text-white/50 group-hover:text-white/80 group-hover:bg-white/[0.08] transition-all shrink-0">
                <ChevronRight className="w-5 h-5" />
              </div>
            </div>
          </Link>

          {/* Automação WhatsApp */}
          <Link href="/marketing" className="block w-full">
            <div className="w-full backdrop-blur-[12px] bg-white/[0.03] border border-white/[0.08] hover:bg-white/[0.06] hover:border-white/[0.12] transition-all duration-300 rounded-[24px] p-5 flex items-center justify-between group cursor-pointer">
              <div className="flex items-center gap-4 min-w-0">
                <div className="p-3 rounded-full bg-[#25D366]/[0.1] text-[#25D366] shrink-0">
                  <Bot className="w-6 h-6" />
                </div>
                <div className="min-w-0">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="font-bold text-white text-base leading-snug">
                      Automação WhatsApp
                    </span>
                    <span className="px-2 py-0.5 rounded-full text-[9px] font-bold bg-[#25D366]/[0.1] text-[#25D366] border border-[#25D366]/[0.2] uppercase tracking-wider">
                      {vzapsEnabled
                        ? whatsappTodayCount > 0
                          ? `${whatsappTodayCount} hoje`
                          : "Ativo"
                        : "Inativo"}
                    </span>
                  </div>
                  <span className="text-xs text-white/50 block mt-1 leading-normal truncate">
                    {vzapsEnabled
                      ? whatsappTodayCount > 0
                        ? `${whatsappTodayCount} mensagem${whatsappTodayCount !== 1 ? "ns" : ""} enviada${whatsappTodayCount !== 1 ? "s" : ""} hoje`
                        : "Ativa — envia às 8h automaticamente"
                      : "Configure para enviar cobranças automáticas"}
                  </span>
                </div>
              </div>
              <div className="p-1.5 rounded-full bg-white/[0.03] border border-white/[0.05] text-white/50 group-hover:text-white/80 group-hover:bg-white/[0.08] transition-all shrink-0">
                <ChevronRight className="w-5 h-5" />
              </div>
            </div>
          </Link>

          {/* Eventos (se habilitado) */}
          {eventsEnabled && (
            <Link href="/eventos" className="block w-full">
              <div className="w-full backdrop-blur-[12px] bg-white/[0.03] border border-white/[0.08] hover:bg-white/[0.06] hover:border-white/[0.12] transition-all duration-300 rounded-[24px] p-5 flex items-center justify-between group cursor-pointer">
                <div className="flex items-center gap-4 min-w-0">
                  <div className="p-3 rounded-full bg-blue-400/[0.1] text-blue-400 shrink-0">
                    <Calendar className="w-6 h-6" />
                  </div>
                  <div className="min-w-0">
                    <span className="font-bold text-white text-base leading-snug block">
                      Eventos
                    </span>
                    <span className="text-xs text-white/50 block mt-1 leading-normal truncate">
                      Gerencie seminários, torneios e graduações
                    </span>
                  </div>
                </div>
                <div className="p-1.5 rounded-full bg-white/[0.03] border border-white/[0.05] text-white/50 group-hover:text-white/80 group-hover:bg-white/[0.08] transition-all shrink-0">
                  <ChevronRight className="w-5 h-5" />
                </div>
              </div>
            </Link>
          )}

          {/* Tutoriais */}
          <Link href="/marketing/tutoriais" className="block w-full">
            <div className="w-full backdrop-blur-[12px] bg-white/[0.03] border border-white/[0.08] hover:bg-white/[0.06] hover:border-white/[0.12] transition-all duration-300 rounded-[24px] p-5 flex items-center justify-between group cursor-pointer">
              <div className="flex items-center gap-4 min-w-0">
                <div className="p-3 rounded-full bg-purple-400/[0.1] text-purple-400 shrink-0">
                  <PlayCircle className="w-6 h-6" />
                </div>
                <div className="min-w-0">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="font-bold text-white text-base leading-snug">Tutoriais</span>
                    {tutorials && tutorials.length > 0 && (
                      <span className="px-2 py-0.5 rounded-full text-[9px] font-bold bg-purple-400/[0.1] text-purple-400 border border-purple-400/[0.2] uppercase tracking-wider">
                        {tutorials.length} total
                      </span>
                    )}
                  </div>
                  <span className="text-xs text-white/50 block mt-1 leading-normal truncate">
                    Gerencie vídeos e guias para os alunos
                  </span>
                </div>
              </div>
              <div className="p-1.5 rounded-full bg-white/[0.03] border border-white/[0.05] text-white/50 group-hover:text-white/80 group-hover:bg-white/[0.08] transition-all shrink-0">
                <ChevronRight className="w-5 h-5" />
              </div>
            </div>
          </Link>

          {/* Site Público e subpáginas (se habilitado) */}
          {siteEnabled && (
            <>
              {/* Site Público */}
              <Link href="/marketing/site" className="block w-full">
                <div className="w-full backdrop-blur-[12px] bg-white/[0.03] border border-white/[0.08] hover:bg-white/[0.06] hover:border-white/[0.12] transition-all duration-300 rounded-[24px] p-5 flex items-center justify-between group cursor-pointer">
                  <div className="flex items-center gap-4 min-w-0">
                    <div className="p-3 rounded-full bg-[#29B6F6]/[0.1] text-[#29B6F6] shrink-0">
                      <Globe className="w-6 h-6" />
                    </div>
                    <div className="min-w-0">
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="font-bold text-white text-base leading-snug">
                          Site Público
                        </span>
                        <span
                          className={`px-2 py-0.5 rounded-full text-[9px] font-bold border uppercase tracking-wider ${
                            heroImage
                              ? "bg-green-400/[0.1] text-green-400 border-green-400/[0.2]"
                              : "bg-amber-400/[0.1] text-amber-400 border-amber-400/[0.2]"
                          }`}
                        >
                          {heroImage ? "Online" : "Incompleto"}
                        </span>
                      </div>
                      <span className="text-xs text-white/50 block mt-1 leading-normal truncate">
                        {heroTitle || "Sem título definido"}
                      </span>
                    </div>
                  </div>
                  <div className="p-1.5 rounded-full bg-white/[0.03] border border-white/[0.05] text-white/50 group-hover:text-white/80 group-hover:bg-white/[0.08] transition-all shrink-0">
                    <ChevronRight className="w-5 h-5" />
                  </div>
                </div>
              </Link>

              {/* Resultados */}
              <Link href="/marketing/resultados" className="block w-full">
                <div className="w-full backdrop-blur-[12px] bg-white/[0.03] border border-white/[0.08] hover:bg-white/[0.06] hover:border-white/[0.12] transition-all duration-300 rounded-[24px] p-5 flex items-center justify-between group cursor-pointer">
                  <div className="flex items-center gap-4 min-w-0">
                    <div className="p-3 rounded-full bg-[#FFCA28]/[0.1] text-[#FFCA28] shrink-0">
                      <Trophy className="w-6 h-6" />
                    </div>
                    <div className="min-w-0">
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="font-bold text-white text-base leading-snug">
                          Resultados
                        </span>
                        <span className="px-2 py-0.5 rounded-full text-[9px] font-bold bg-blue-400/[0.1] text-blue-400 border border-blue-400/[0.2] uppercase tracking-wider">
                          {galleryPhotos} itens
                        </span>
                      </div>
                      <span className="text-xs text-white/50 block mt-1 leading-normal truncate">
                        {galleryPhotos} foto{galleryPhotos !== 1 ? "s" : ""} e conquista
                        {galleryPhotos !== 1 ? "s" : ""}
                      </span>
                    </div>
                  </div>
                  <div className="p-1.5 rounded-full bg-white/[0.03] border border-white/[0.05] text-white/50 group-hover:text-white/80 group-hover:bg-white/[0.08] transition-all shrink-0">
                    <ChevronRight className="w-5 h-5" />
                  </div>
                </div>
              </Link>

              {/* Depoimentos */}
              <Link href="/marketing/depoimentos" className="block w-full">
                <div className="w-full backdrop-blur-[12px] bg-white/[0.03] border border-white/[0.08] hover:bg-white/[0.06] hover:border-white/[0.12] transition-all duration-300 rounded-[24px] p-5 flex items-center justify-between group cursor-pointer">
                  <div className="flex items-center gap-4 min-w-0">
                    <div className="p-3 rounded-full bg-[#66BB6A]/[0.1] text-[#66BB6A] shrink-0">
                      <MessageSquare className="w-6 h-6" />
                    </div>
                    <div className="min-w-0">
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="font-bold text-white text-base leading-snug">
                          Depoimentos
                        </span>
                        {pendingTestimonials > 0 && (
                          <span className="px-2 py-0.5 rounded-full text-[9px] font-bold bg-red-400/[0.1] text-red-400 border border-red-400/[0.2] uppercase tracking-wider animate-pulse">
                            {pendingTestimonials} novo(s)
                          </span>
                        )}
                      </div>
                      <span className="text-xs text-white/50 block mt-1 leading-normal truncate">
                        {approvedTestimonials} aprovado{approvedTestimonials !== 1 ? "s" : ""}
                      </span>
                    </div>
                  </div>
                  <div className="p-1.5 rounded-full bg-white/[0.03] border border-white/[0.05] text-white/50 group-hover:text-white/80 group-hover:bg-white/[0.08] transition-all shrink-0">
                    <ChevronRight className="w-5 h-5" />
                  </div>
                </div>
              </Link>
            </>
          )}
        </div>
      </div>
    </div>
  );
}
