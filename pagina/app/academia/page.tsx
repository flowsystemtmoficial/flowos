"use client";

import React, { useState, useEffect } from "react";
import Image from "next/image";

// Configurações
const WHATSAPP_NUMBER = "5511999999999";
const ACADEMIA_NAME = "FORJA CT";

interface Modality {
  id: string;
  name: string;
  description: string;
  gradient: string;
  svgIcon: React.ReactNode;
}

interface ClassSchedule {
  time: string;
  modality: string;
  instructor: string;
  level: string;
  spots: number;
}

const MODALITIES: Modality[] = [
  {
    id: "muaythai",
    name: "Muay Thai",
    description: "A Arte das Oito Armas. Domine cotoveladas, joelhadas, socos e chutes devastadores com precisão cirúrgica.",
    gradient: "from-red-950/80 via-zinc-900 to-zinc-950",
    svgIcon: (
      <svg className="w-12 h-12 text-red-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={1.5}>
        <path strokeLinecap="round" strokeLinejoin="round" d="M3.75 13.5l10.5-11.25L12 10.5h8.25L9.75 21.75 12 13.5H3.75z" />
      </svg>
    )
  },
  {
    id: "jiujitsu",
    name: "Jiu-Jitsu",
    description: "A Arte Suave. Aprenda técnicas de controle, quedas, raspagens e finalizações para anular qualquer oponente.",
    gradient: "from-zinc-900 via-zinc-900 to-zinc-950",
    svgIcon: (
      <svg className="w-12 h-12 text-red-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={1.5}>
        <path strokeLinecap="round" strokeLinejoin="round" d="M9 12.75L11.25 15 15 9.75M21 12c0 1.268-.63 2.39-1.593 3.068a3.745 3.745 0 01-1.043 3.296 3.745 3.745 0 01-3.296 1.043A3.745 3.745 0 0112 21c-1.268 0-2.39-.63-3.068-1.593a3.746 3.746 0 01-3.296-1.043 3.745 3.745 0 01-1.043-3.296A3.745 3.745 0 013 12c0-1.268.63-2.39 1.593-3.068a3.745 3.745 0 011.043-3.296 3.746 3.746 0 013.296-1.043A3.746 3.746 0 0112 3c1.268 0 2.39.63 3.068 1.593a3.746 3.746 0 013.296 1.043 3.746 3.746 0 011.043 3.296A3.745 3.745 0 0121 12z" />
      </svg>
    )
  },
  {
    id: "boxe",
    name: "Boxe",
    description: "A Nobre Arte. Desenvolva esquivas rápidas, jogo de pernas impecável, resistência extrema e socos de nocaute.",
    gradient: "from-red-900/40 via-zinc-900 to-zinc-950",
    svgIcon: (
      <svg className="w-12 h-12 text-red-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={1.5}>
        <path strokeLinecap="round" strokeLinejoin="round" d="M12 9v3.75m0-10.036A11.959 11.959 0 013.598 6 11.99 11.99 0 003 9.75c0 5.592 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.31-.21-2.57-.598-3.75h-.152c-3.196 0-6.1-1.249-8.25-3.286zm0 13.036h.008v.008H12v-.008z" />
      </svg>
    )
  },
  {
    id: "mma",
    name: "MMA",
    description: "Artes Marciais Mistas. O combate completo. Integre técnicas de pé e de chão no cenário mais real de combate.",
    gradient: "from-zinc-800 via-zinc-900 to-zinc-950",
    svgIcon: (
      <svg className="w-12 h-12 text-red-500" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={1.5}>
        <path strokeLinecap="round" strokeLinejoin="round" d="M12.75 3.03v.568c0 .334.148.65.405.864l4.061 3.385a1.125 1.125 0 01.442.863v1.169c0 .24.115.467.31.621l3.19 2.55a1.125 1.125 0 01.376 1.024l-.407 2.035a1.125 1.125 0 01-.823.873l-2.617.654a1.125 1.125 0 00-.808.808l-.654 2.617a1.125 1.125 0 01-.873.823l-2.035.407a1.125 1.125 0 01-1.024-.376l-2.55-3.19a1.125 1.125 0 00-.621-.31H9.75a1.125 1.125 0 01-.863-.442l-3.385-4.061A1.125 1.125 0 004.638 9.75H4.07a1.125 1.125 0 01-.864-.405L1.82 5.284a1.125 1.125 0 01.376-1.704l2.035-.814a1.125 1.125 0 00.708-.708l.814-2.035a1.125 1.125 0 011.704-.376l3.385 2.822c.217.18.49.28.773.28z" />
      </svg>
    )
  }
];

const WEEKDAYS = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"];

const SCHEDULE_DATA: Record<string, ClassSchedule[]> = {
  "Seg": [
    { time: "07:00", modality: "Muay Thai", instructor: "Prof. Bruno Silva", level: "Iniciante", spots: 4 },
    { time: "12:00", modality: "Jiu-Jitsu", instructor: "Mestre Rafael Lima", level: "Geral", spots: 7 },
    { time: "18:00", modality: "Boxe", instructor: "Prof. Marcos 'Iron'", level: "Geral", spots: 3 },
    { time: "19:30", modality: "Jiu-Jitsu", instructor: "Mestre Rafael Lima", level: "Avançado", spots: 2 },
    { time: "21:00", modality: "MMA", instructor: "Prof. Bruno Silva", level: "Competidores", spots: 5 }
  ],
  "Ter": [
    { time: "07:00", modality: "Boxe", instructor: "Prof. Marcos 'Iron'", level: "Geral", spots: 5 },
    { time: "12:00", modality: "Muay Thai", instructor: "Prof. Bruno Silva", level: "Geral", spots: 8 },
    { time: "18:00", modality: "Jiu-Jitsu", instructor: "Mestre Rafael Lima", level: "Geral", spots: 4 },
    { time: "19:30", modality: "Muay Thai", instructor: "Prof. Bruno Silva", level: "Avançado", spots: 3 },
    { time: "21:00", modality: "Boxe", instructor: "Prof. Marcos 'Iron'", level: "Sparring", spots: 6 }
  ],
  "Qua": [
    { time: "07:00", modality: "Muay Thai", instructor: "Prof. Bruno Silva", level: "Iniciante", spots: 5 },
    { time: "12:00", modality: "Jiu-Jitsu", instructor: "Mestre Rafael Lima", level: "Geral", spots: 6 },
    { time: "18:00", modality: "Boxe", instructor: "Prof. Marcos 'Iron'", level: "Geral", spots: 2 },
    { time: "19:30", modality: "Jiu-Jitsu", instructor: "Mestre Rafael Lima", level: "Avançado", spots: 4 },
    { time: "21:00", modality: "MMA", instructor: "Prof. Bruno Silva", level: "Competidores", spots: 3 }
  ],
  "Qui": [
    { time: "07:00", modality: "Boxe", instructor: "Prof. Marcos 'Iron'", level: "Geral", spots: 6 },
    { time: "12:00", modality: "Muay Thai", instructor: "Prof. Bruno Silva", level: "Geral", spots: 9 },
    { time: "18:00", modality: "Jiu-Jitsu", instructor: "Mestre Rafael Lima", level: "Geral", spots: 5 },
    { time: "19:30", modality: "Muay Thai", instructor: "Prof. Bruno Silva", level: "Avançado", spots: 2 },
    { time: "21:00", modality: "Boxe", instructor: "Prof. Marcos 'Iron'", level: "Sparring", spots: 4 }
  ],
  "Sex": [
    { time: "07:00", modality: "Muay Thai", instructor: "Prof. Bruno Silva", level: "Geral", spots: 6 },
    { time: "12:00", modality: "Jiu-Jitsu", instructor: "Mestre Rafael Lima", level: "Geral", spots: 8 },
    { time: "18:00", modality: "Boxe", instructor: "Prof. Marcos 'Iron'", level: "Geral", spots: 4 },
    { time: "19:30", modality: "Jiu-Jitsu", instructor: "Mestre Rafael Lima", level: "Treino Livre", spots: 12 },
    { time: "21:00", modality: "MMA", instructor: "Prof. Bruno Silva", level: "Cardio Boxe", spots: 5 }
  ],
  "Sáb": [
    { time: "09:00", modality: "Boxe", instructor: "Prof. Marcos 'Iron'", level: "Sparring Geral", spots: 5 },
    { time: "10:30", modality: "Jiu-Jitsu", instructor: "Mestre Rafael Lima", level: "Open Mat", spots: 15 },
    { time: "12:00", modality: "Muay Thai", instructor: "Prof. Bruno Silva", level: "Avançado", spots: 6 }
  ]
};

export default function AcademiaPage() {
  const [selectedDay, setSelectedDay] = useState("Seg");
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [modalType, setModalType] = useState<"experimental" | "slot">("experimental");
  const [clientName, setClientName] = useState("");
  const [clientPhone, setClientPhone] = useState("");
  const [selectedModality, setSelectedModality] = useState("Muay Thai");
  const [selectedSlot, setSelectedSlot] = useState<ClassSchedule | null>(null);

  // Detectar dia atual ao iniciar
  useEffect(() => {
    const daysMap = ["Sáb", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"];
    const currentDayIndex = new Date().getDay(); // 0 = Dom, 1 = Seg...
    const currentDayName = currentDayIndex === 0 ? "Seg" : daysMap[currentDayIndex];
    setSelectedDay(currentDayName);
  }, []);

  const openExperimentalBooking = () => {
    setModalType("experimental");
    setSelectedSlot(null);
    setIsModalOpen(true);
  };

  const openSlotBooking = (slot: ClassSchedule) => {
    setModalType("slot");
    setSelectedSlot(slot);
    setSelectedModality(slot.modality);
    setIsModalOpen(true);
  };

  const handleSubmitBooking = (e: React.FormEvent) => {
    e.preventDefault();
    if (!clientName.trim()) return;

    let textMessage = "";
    if (modalType === "experimental") {
      textMessage = `Olá! Meu nome é ${clientName}. Quero agendar uma aula experimental de *${selectedModality}* no ${ACADEMIA_NAME}. Como funcionam os planos?`;
    } else if (selectedSlot) {
      textMessage = `Olá! Meu nome é ${clientName}. Quero reservar minha vaga na aula de *${selectedSlot.modality}* na *${selectedDay}-feira* às *${selectedSlot.time}* com o instrutor ${selectedSlot.instructor}.`;
    }

    const whatsappUrl = `https://api.whatsapp.com/send?phone=${WHATSAPP_NUMBER}&text=${encodeURIComponent(textMessage)}`;
    
    // Abrir o WhatsApp
    window.open(whatsappUrl, "_blank");
    
    // Fechar modal e limpar
    setIsModalOpen(false);
    setClientName("");
  };

  return (
    <div className="min-h-screen text-zinc-100 font-sans relative overflow-x-hidden pb-24 selection:bg-red-600 selection:text-white" style={{ backgroundColor: "#09090b" }}>
      
      {/* Background Gritty Texture & Overlay */}
      <div className="absolute inset-0 z-0 pointer-events-none opacity-40 bg-[linear-gradient(rgba(255,255,255,0.015)_1px,transparent_1px),linear-gradient(90deg,rgba(255,255,255,0.015)_1px,transparent_1px)] bg-[size:20px_20px]" />
      <div className="absolute inset-0 z-0 pointer-events-none bg-[radial-gradient(circle_at_50%_20%,rgba(220,38,38,0.12),transparent_60%)]" />

      {/* Container Principal Mobile-First Centrado */}
      <main className="max-w-md mx-auto min-h-screen border-x border-zinc-900 bg-zinc-950 shadow-[0_0_50px_rgba(0,0,0,0.8)] relative z-10">
        
        {/* Header */}
        <header className="p-4 border-b border-zinc-900 bg-zinc-950/90 sticky top-0 z-40 backdrop-blur-md flex items-center justify-between">
          <div className="flex items-center gap-2">
            <span className="w-2.5 h-2.5 bg-red-600 animate-pulse rounded-none transform rotate-45" />
            <h1 className="text-xl font-black italic tracking-tighter text-white">
              {ACADEMIA_NAME}
            </h1>
          </div>
          <span className="text-xs font-mono font-bold tracking-widest text-red-500 uppercase border border-red-600/30 px-2 py-0.5 transform -skew-x-12 bg-red-950/20">
            AULA EXPERIMENTAL GRÁTIS
          </span>
        </header>

        {/* Hero Section */}
        <section className="relative h-[480px] flex flex-col justify-end p-6 overflow-hidden border-b-2 border-red-600">
          {/* Hero BG Image & Vignette */}
          <div className="absolute inset-0 z-0">
            <Image
              src="/images/academia/hero_bg.png"
              alt="Forje Sua Disciplina"
              fill
              priority
              className="object-cover object-center brightness-50 contrast-125 scale-105"
            />
            <div className="absolute inset-0 bg-gradient-to-t from-zinc-950 via-zinc-950/60 to-transparent" />
            <div className="absolute inset-0 bg-gradient-to-r from-zinc-950 via-transparent to-zinc-950" />
            <div className="absolute inset-0 bg-[radial-gradient(circle_at_bottom,rgba(220,38,38,0.25),transparent_70%)]" />
          </div>

          <div className="relative z-10 flex flex-col gap-4">
            <div className="space-y-1">
              <span className="inline-block bg-red-600 text-white font-mono text-xs font-black tracking-widest px-2 py-1 uppercase transform -skew-x-12">
                DISCIPLINA • PODER • RESPEITO
              </span>
              <h2 className="text-4xl xs:text-5xl font-black italic tracking-tight uppercase leading-none text-white text-shadow-md">
                FORJE SUA <br />
                <span className="text-transparent bg-clip-text bg-gradient-to-r from-red-500 via-red-600 to-red-700 font-extrabold filter drop-shadow-[0_2px_8px_rgba(220,38,38,0.4)]">
                  DISCIPLINA
                </span>
              </h2>
            </div>

            <p className="text-zinc-400 text-sm font-medium leading-relaxed max-w-sm">
              Sem desculpas. Sem fraqueza. Treine com campeões mundiais nas melhores modalidades de luta. Dê o primeiro passo hoje.
            </p>

            <button
              onClick={openExperimentalBooking}
              className="group relative w-full bg-red-600 hover:bg-red-700 active:scale-98 transition-all duration-150 py-4 font-black uppercase tracking-wider text-white text-base rounded-none border border-red-500 shadow-[0_4px_20px_rgba(220,38,38,0.4)] overflow-hidden"
            >
              <div className="absolute inset-0 bg-white/10 translate-y-full group-hover:translate-y-0 transition-transform duration-300 ease-out" />
              <span className="relative z-10 flex items-center justify-center gap-2">
                Agendar Aula Gratuita
                <svg className="w-5 h-5 animate-bounce-horizontal" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={3}>
                  <path strokeLinecap="round" strokeLinejoin="round" d="M13.5 4.5L21 12m0 0l-7.5 7.5M21 12H3" />
                </svg>
              </span>
            </button>
          </div>
        </section>

        {/* Modalidades Strip */}
        <section className="py-8 bg-zinc-950">
          <div className="px-6 mb-4 flex items-baseline justify-between">
            <h3 className="text-2xl font-black italic uppercase tracking-tighter text-white">
              MODALIDADES
            </h3>
            <span className="text-xs font-mono font-bold text-red-500 animate-pulse">DESLIZE PARA VER &rarr;</span>
          </div>

          {/* Horizontal Scroll list */}
          <div className="flex gap-4 overflow-x-auto px-6 pb-4 no-scrollbar snap-x snap-mandatory">
            {MODALITIES.map((mod) => (
              <div
                key={mod.id}
                className="min-w-[280px] w-[280px] shrink-0 bg-gradient-to-b border border-zinc-800 rounded-none snap-start p-5 relative overflow-hidden group flex flex-col justify-between h-72 transition-all duration-300 hover:border-red-600/50"
                style={{
                  backgroundImage: `radial-gradient(circle at 100% 0%, rgba(220, 38, 38, 0.1), transparent), linear-gradient(to bottom, #18181b, #09090b)`
                }}
              >
                {/* Visual Brutalist Pattern background */}
                <div className="absolute right-0 bottom-0 opacity-5 pointer-events-none translate-x-4 translate-y-4">
                  {mod.svgIcon}
                </div>
                
                <div className="space-y-4">
                  <div className="flex justify-between items-start">
                    <div className="p-3 bg-zinc-900 border border-zinc-800 transform group-hover:scale-110 group-hover:border-red-600/40 transition-all duration-300">
                      {mod.svgIcon}
                    </div>
                    <span className="font-mono text-zinc-600 text-sm font-bold">/0{MODALITIES.findIndex(m => m.id === mod.id) + 1}</span>
                  </div>

                  <div>
                    <h4 className="text-xl font-black uppercase tracking-tight text-white group-hover:text-red-500 transition-colors">
                      {mod.name}
                    </h4>
                    <p className="text-zinc-400 text-xs mt-2 leading-relaxed font-light">
                      {mod.description}
                    </p>
                  </div>
                </div>

                <button
                  onClick={() => {
                    setModalType("experimental");
                    setSelectedModality(mod.name);
                    setSelectedSlot(null);
                    setIsModalOpen(true);
                  }}
                  className="mt-4 border-t border-zinc-800 pt-3 text-left w-full flex items-center justify-between text-xs font-mono font-black text-red-500 hover:text-red-400 group-hover:translate-x-1 transition-all"
                >
                  <span>AGENDAR TREINO</span>
                  <span>&rarr;</span>
                </button>
              </div>
            ))}
          </div>
        </section>

        {/* Schedule (Grade de Horários) */}
        <section className="py-8 border-t border-zinc-900 bg-zinc-950/40">
          <div className="px-6 mb-6">
            <span className="font-mono text-xs font-black tracking-widest text-red-500 uppercase">
              CONFIRME SEU HORÁRIO
            </span>
            <h3 className="text-2xl font-black italic uppercase tracking-tighter text-white mt-1">
              GRADE DE AULAS
            </h3>
          </div>

          {/* Selector de Dias */}
          <div className="flex px-6 gap-2 overflow-x-auto no-scrollbar mb-6">
            {WEEKDAYS.map((day) => (
              <button
                key={day}
                onClick={() => setSelectedDay(day)}
                className={`px-4 py-2 text-sm font-black uppercase transition-all duration-150 transform -skew-x-6 shrink-0 rounded-none border ${
                  selectedDay === day
                    ? "bg-red-600 border-red-500 text-white shadow-[0_2px_10px_rgba(220,38,38,0.3)]"
                    : "bg-zinc-900 border-zinc-800 text-zinc-400 hover:border-zinc-700 hover:text-white"
                }`}
              >
                {day === "Seg" ? "Segunda" : day === "Ter" ? "Terça" : day === "Qua" ? "Quarta" : day === "Qui" ? "Quinta" : day === "Sex" ? "Sexta" : "Sábado"}
              </button>
            ))}
          </div>

          {/* Listagem de Aulas */}
          <div className="px-6 space-y-3">
            {SCHEDULE_DATA[selectedDay]?.map((slot, index) => (
              <div
                key={index}
                className="flex items-center justify-between p-4 bg-zinc-900/60 border border-zinc-900 hover:border-red-600/30 transition-all rounded-none"
              >
                <div className="flex items-center gap-4">
                  {/* Horário */}
                  <div className="text-center bg-zinc-900 border border-zinc-800 px-3 py-2">
                    <span className="block text-base font-black tracking-tighter text-white font-mono">
                      {slot.time}
                    </span>
                    <span className="text-[10px] text-zinc-500 uppercase font-bold tracking-tight">
                      HORA
                    </span>
                  </div>

                  {/* Informações da Aula */}
                  <div>
                    <div className="flex items-center gap-2">
                      <h4 className="text-sm font-black uppercase text-white tracking-tight">
                        {slot.modality}
                      </h4>
                      <span className="text-[9px] font-mono font-bold px-1.5 py-0.2 bg-red-950/40 border border-red-600/30 text-red-500 uppercase">
                        {slot.level}
                      </span>
                    </div>
                    <p className="text-xs text-zinc-400 mt-1">
                      {slot.instructor}
                    </p>
                  </div>
                </div>

                {/* Ação Reserva */}
                <div className="text-right flex flex-col items-end gap-1">
                  <span className="text-[10px] font-mono text-zinc-500">
                    {slot.spots} vagas rest.
                  </span>
                  <button
                    onClick={() => openSlotBooking(slot)}
                    className="px-3 py-1.5 text-xs font-black uppercase tracking-wider bg-red-600/10 hover:bg-red-600 hover:text-white text-red-500 border border-red-600/30 hover:border-red-500 transition-all duration-150"
                  >
                    RESERVAR
                  </button>
                </div>
              </div>
            ))}
          </div>
        </section>

        {/* Social Proof (Estatísticas brutais) */}
        <section className="py-12 px-6 border-t border-zinc-900 bg-zinc-950">
          <div className="grid grid-cols-2 gap-4">
            <div className="p-5 bg-zinc-900 border border-zinc-800 text-center relative overflow-hidden group">
              <span className="absolute top-0 right-0 w-8 h-8 bg-red-600/5 rotate-45 transform translate-x-4 -translate-y-4" />
              <p className="text-3xl font-black text-red-500 tracking-tight font-mono group-hover:scale-110 transition-transform">
                +500
              </p>
              <p className="text-[10px] font-mono font-bold text-zinc-400 uppercase tracking-widest mt-1">
                Alunos Ativos
              </p>
            </div>
            
            <div className="p-5 bg-zinc-900 border border-zinc-800 text-center relative overflow-hidden group">
              <span className="absolute top-0 right-0 w-8 h-8 bg-red-600/5 rotate-45 transform translate-x-4 -translate-y-4" />
              <p className="text-3xl font-black text-red-500 tracking-tight font-mono group-hover:scale-110 transition-transform">
                100%
              </p>
              <p className="text-[10px] font-mono font-bold text-zinc-400 uppercase tracking-widest mt-1">
                Tatame Olímpico
              </p>
            </div>

            <div className="p-5 bg-zinc-900 border border-zinc-800 text-center relative overflow-hidden group">
              <span className="absolute top-0 right-0 w-8 h-8 bg-red-600/5 rotate-45 transform translate-x-4 -translate-y-4" />
              <p className="text-3xl font-black text-red-500 tracking-tight font-mono group-hover:scale-110 transition-transform">
                10+
              </p>
              <p className="text-[10px] font-mono font-bold text-zinc-400 uppercase tracking-widest mt-1">
                Prof. Campeões
              </p>
            </div>

            <div className="p-5 bg-zinc-900 border border-zinc-800 text-center relative overflow-hidden group">
              <span className="absolute top-0 right-0 w-8 h-8 bg-red-600/5 rotate-45 transform translate-x-4 -translate-y-4" />
              <p className="text-3xl font-black text-red-500 tracking-tight font-mono group-hover:scale-110 transition-transform">
                6 DIAS
              </p>
              <p className="text-[10px] font-mono font-bold text-zinc-400 uppercase tracking-widest mt-1">
                Aberto p/ Treino
              </p>
            </div>
          </div>

          <div className="mt-8 p-6 bg-gradient-to-r from-red-950/20 via-zinc-900 to-zinc-900 border border-zinc-800 relative">
            <span className="absolute top-0 left-0 bg-red-600 text-white font-mono text-[9px] font-black px-2 py-0.5 uppercase tracking-widest">
              NOSSA FILOSOFIA
            </span>
            <p className="text-sm font-semibold italic text-white mt-2 leading-relaxed">
              &quot;A dor é temporária, o orgulho de desistir é eterno. No tatame nós não treinamos apenas o corpo, moldamos o espírito para suportar qualquer tempestade.&quot;
            </p>
            <p className="text-xs font-mono font-black text-red-500 mt-3 text-right uppercase">
              — MESTRE RAFAEL LIMA
            </p>
          </div>
        </section>

        {/* Footer info */}
        <footer className="p-8 border-t border-zinc-900 bg-zinc-950 text-center">
          <p className="text-xs text-zinc-600">
            &copy; {new Date().getFullYear()} {ACADEMIA_NAME}. Todos os direitos reservados.
          </p>
          <p className="text-[10px] text-zinc-700 mt-2 font-mono uppercase tracking-widest">
            Treino duro. Mente forte. Sem desculpas.
          </p>
        </footer>

        {/* Sticky Action Bar */}
        <div className="fixed bottom-0 left-0 right-0 z-40 max-w-md mx-auto px-4 pb-4 pt-2 bg-gradient-to-t from-zinc-950 via-zinc-950/95 to-transparent backdrop-blur-sm border-t border-zinc-900/50">
          <button
            onClick={openExperimentalBooking}
            className="w-full bg-red-600 hover:bg-red-700 active:scale-98 text-white py-3.5 px-6 font-black uppercase tracking-wider text-sm flex items-center justify-between border border-red-500 shadow-[0_10px_30px_rgba(220,38,38,0.4)] transition-all rounded-none"
          >
            <span className="flex items-center gap-2">
              {/* Luz vermelha pulsante */}
              <span className="relative flex h-3 w-3">
                <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-white opacity-75"></span>
                <span className="relative inline-flex rounded-full h-3 w-3 bg-white"></span>
              </span>
              FALE COM O MESTRE
            </span>
            
            <div className="flex items-center gap-2">
              <span className="text-[10px] font-mono tracking-widest text-white/90">AULA GRÁTIS</span>
              <svg className="w-5 h-5 fill-white text-red-600" viewBox="0 0 24 24">
                <path d="M12.012 2c-5.506 0-9.989 4.478-9.99 9.984a9.96 9.96 0 001.37 5.054L2 22l5.077-1.332a9.936 9.936 0 004.93 1.302h.004c5.505 0 9.988-4.479 9.99-9.986.002-2.67-1.037-5.18-2.929-7.073C17.18 3.018 14.671 2 12.012 2zm5.727 14.18c-.313.88-1.525 1.615-2.222 1.705-.624.08-1.393.144-4.144-.993-3.518-1.453-5.787-5.029-5.962-5.263-.176-.233-1.403-1.864-1.403-3.553 0-1.688.88-2.518 1.194-2.855.313-.337.683-.42.91-.42.227 0 .454.002.653.012.213.01.498-.04.78.638.314.757 1.054 2.57 1.14 2.74.084.17.141.37.028.597-.114.228-.17.37-.34.57-.17.198-.358.441-.512.593-.17.17-.348.354-.15.69.198.337.883 1.452 1.892 2.348 1.3 1.157 2.395 1.517 2.737 1.687.34.17.54.14.74-.085.197-.228.853-.993 1.08-1.335.228-.34.455-.285.768-.17.313.114 1.993.982 2.334 1.153.34.17.568.256.653.4.085.143.085.826-.228 1.705z" />
              </svg>
            </div>
          </button>
        </div>

        {/* Modal de Reserva */}
        {isModalOpen && (
          <div className="fixed inset-0 z-50 flex items-end justify-center bg-black/85 backdrop-blur-sm p-4 animate-fade-in">
            <div className="w-full max-w-sm bg-zinc-950 border-2 border-red-600 p-6 relative rounded-none animate-slide-up shadow-[0_0_40px_rgba(220,38,38,0.3)]">
              
              {/* Botão de Fechar */}
              <button
                onClick={() => setIsModalOpen(false)}
                className="absolute top-4 right-4 text-zinc-500 hover:text-white font-mono text-sm"
              >
                [FECHAR]
              </button>

              <div className="mb-6">
                <span className="font-mono text-xs font-black text-red-500 uppercase tracking-widest">
                  {modalType === "experimental" ? "AULA GRATUITA" : "RESERVA DE VAGA"}
                </span>
                <h4 className="text-xl font-black uppercase text-white mt-1">
                  {modalType === "experimental" ? "Iniciar minha Jornada" : "Garantir Vaga na Aula"}
                </h4>
                {selectedSlot && (
                  <p className="text-xs text-zinc-400 mt-1 font-mono">
                    {selectedSlot.modality} • {selectedDay} às {selectedSlot.time}
                  </p>
                )}
              </div>

              <form onSubmit={handleSubmitBooking} className="space-y-4">
                <div>
                  <label className="block text-[10px] font-mono font-black text-zinc-400 uppercase tracking-wider mb-1">
                    SEU NOME COMPLETO
                  </label>
                  <input
                    type="text"
                    required
                    placeholder="Digite seu nome"
                    value={clientName}
                    onChange={(e) => setClientName(e.target.value)}
                    className="w-full bg-zinc-900 border border-zinc-800 text-white p-3 text-sm focus:outline-none focus:border-red-600 rounded-none font-medium"
                  />
                </div>

                {modalType === "experimental" && (
                  <div>
                    <label className="block text-[10px] font-mono font-black text-zinc-400 uppercase tracking-wider mb-1">
                      SELECIONE A MODALIDADE
                    </label>
                    <select
                      value={selectedModality}
                      onChange={(e) => setSelectedModality(e.target.value)}
                      className="w-full bg-zinc-900 border border-zinc-800 text-white p-3 text-sm focus:outline-none focus:border-red-600 rounded-none font-bold"
                    >
                      <option value="Muay Thai">Muay Thai</option>
                      <option value="Jiu-Jitsu">Jiu-Jitsu</option>
                      <option value="Boxe">Boxe</option>
                      <option value="MMA">MMA</option>
                    </select>
                  </div>
                )}

                <button
                  type="submit"
                  className="w-full bg-red-600 hover:bg-red-700 text-white py-3.5 font-black uppercase tracking-wider text-xs rounded-none border border-red-500 shadow-[0_5px_15px_rgba(220,38,38,0.3)] transition-all flex items-center justify-center gap-2"
                >
                  <svg className="w-4 h-4 fill-white" viewBox="0 0 24 24">
                    <path d="M12.012 2c-5.506 0-9.989 4.478-9.99 9.984a9.96 9.96 0 001.37 5.054L2 22l5.077-1.332a9.936 9.936 0 004.93 1.302h.004c5.505 0 9.988-4.479 9.99-9.986.002-2.67-1.037-5.18-2.929-7.073C17.18 3.018 14.671 2 12.012 2zm5.727 14.18c-.313.88-1.525 1.615-2.222 1.705-.624.08-1.393.144-4.144-.993-3.518-1.453-5.787-5.029-5.962-5.263-.176-.233-1.403-1.864-1.403-3.553 0-1.688.88-2.518 1.194-2.855.313-.337.683-.42.91-.42.227 0 .454.002.653.012.213.01.498-.04.78.638.314.757 1.054 2.57 1.14 2.74.084.17.141.37.028.597-.114.228-.17.37-.34.57-.17.198-.358.441-.512.593-.17.17-.348.354-.15.69.198.337.883 1.452 1.892 2.348 1.3 1.157 2.395 1.517 2.737 1.687.34.17.54.14.74-.085.197-.228.853-.993 1.08-1.335.228-.34.455-.285.768-.17.313.114 1.993.982 2.334 1.153.34.17.568.256.653.4.085.143.085.826-.228 1.705z" />
                  </svg>
                  CONFIRMAR NO WHATSAPP
                </button>
              </form>
            </div>
          </div>
        )}
      </main>

      {/* Estilos e Animações customizadas embutidas */}
      <style jsx global>{`
        /* Animação bounce horizontal customizada */
        @keyframes bounceHorizontal {
          0%, 100% { transform: translateX(0); }
          50% { transform: translateX(4px); }
        }
        .animate-bounce-horizontal {
          animation: bounceHorizontal 1s infinite;
        }

        /* Animação de fade-in para o modal */
        @keyframes fadeIn {
          from { opacity: 0; }
          to { opacity: 1; }
        }
        .animate-fade-in {
          animation: fadeIn 0.2s ease-out forwards;
        }

        /* Animação de slide-up para o modal */
        @keyframes slideUp {
          from { transform: translateY(20px); opacity: 0; }
          to { transform: translateY(0); opacity: 1; }
        }
        .animate-slide-up {
          animation: slideUp 0.3s cubic-bezier(0.16, 1, 0.3, 1) forwards;
        }

        /* Ocultar barra de rolagem */
        .no-scrollbar::-webkit-scrollbar {
          display: none;
        }
        .no-scrollbar {
          -ms-overflow-style: none;
          scrollbar-width: none;
        }
      `}</style>
    </div>
  );
}
