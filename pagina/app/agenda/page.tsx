"use client";

import React, { useState, useEffect } from "react";
import Image from "next/image";

// Definição dos tipos
interface Barber {
  id: string;
  name: string;
  role: string;
  image: string;
  rating: number;
  reviews: number;
}

interface Service {
  id: string;
  name: string;
  price: number;
  duration: number;
  description: string;
}

interface DateDay {
  dateStr: string;
  dayOfWeek: string;
  dayOfMonth: number;
  monthStr: string;
  fullDateLabel: string;
}

interface TimeSlot {
  time: string;
  isAvailable: boolean;
}

// Barbeiros da Barbearia VIP (fotos geradas por IA previamente)
const BARBERS: Barber[] = [
  {
    id: "enzo",
    name: "Enzo Cavalcanti",
    role: "Master Barber",
    image: "/images/barbers/enzo.png",
    rating: 4.9,
    reviews: 154
  },
  {
    id: "victor",
    name: "Victor Hugo",
    role: "Fade Specialist",
    image: "/images/barbers/victor.png",
    rating: 4.8,
    reviews: 120
  },
  {
    id: "sofia",
    name: "Sofia Martins",
    role: "Visagista & Stylist",
    image: "/images/barbers/sofia.png",
    rating: 5.0,
    reviews: 95
  },
  {
    id: "marcus",
    name: "Marcus Aurelius",
    role: "Barber Director",
    image: "/images/barbers/marcus.png",
    rating: 4.9,
    reviews: 312
  }
];

// Serviços Premium
const SERVICES: Service[] = [
  {
    id: "corte",
    name: "Corte Premium",
    price: 90.00,
    duration: 45,
    description: "Corte personalizado com lavagem premium, shampoo importado e finalização com pomada modeladora."
  },
  {
    id: "barba",
    name: "Barba na Toalha Quente",
    price: 70.00,
    duration: 30,
    description: "Barba feita à navalha clássica, espuma aquecida, toalha quente aromática e óleo hidratante de elite."
  },
  {
    id: "combo",
    name: "Corte & Barba VIP (Combo)",
    price: 150.00,
    duration: 80,
    description: "Corte Premium + Barba na Toalha Quente + Massagem capilar relaxante e uma dose de whisky ou café gourmet."
  },
  {
    id: "terapia",
    name: "Terapia Capilar & Selagem",
    price: 110.00,
    duration: 50,
    description: "Tratamento profundo contra oleosidade e queda, hidratação a vapor e massagem relaxante no couro cabeludo."
  },
  {
    id: "coloracao",
    name: "Camuflagem de Fios",
    price: 80.00,
    duration: 45,
    description: "Disfarce natural de fios brancos com tonalizantes importados de alta qualidade."
  }
];

export default function AgendaPage() {
  const [selectedBarber, setSelectedBarber] = useState<Barber>(BARBERS[0]);
  const [dates, setDates] = useState<DateDay[]>([]);
  const [selectedDate, setSelectedDate] = useState<string>("");
  const [timeSlots, setTimeSlots] = useState<TimeSlot[]>([]);
  const [selectedTime, setSelectedTime] = useState<string>("");
  const [selectedServices, setSelectedServices] = useState<string[]>(["corte"]); // Padrão selecionado Corte
  const [isSuccessModalOpen, setIsSuccessModalOpen] = useState(false);
  const [notificationActive, setNotificationActive] = useState(true);
  const [showNotificationToast, setShowNotificationToast] = useState(false);
  const [notificationMsg, setNotificationMsg] = useState("");
  const [userName, setUserName] = useState("VIP Guest");
  const [isChangingName, setIsChangingName] = useState(false);
  const [tempName, setTempName] = useState("VIP Guest");

  // Gerar dias dinamicamente ao carregar
  useEffect(() => {
    const days: DateDay[] = [];
    const weekDays = ["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"];
    const months = ["Jan", "Fev", "Mar", "Abr", "Mai", "Jun", "Jul", "Ago", "Set", "Out", "Nov", "Dez"];

    for (let i = 0; i < 7; i++) {
      const d = new Date();
      d.setDate(d.getDate() + i);
      days.push({
        dateStr: d.toISOString().split("T")[0],
        dayOfWeek: weekDays[d.getDay()],
        dayOfMonth: d.getDate(),
        monthStr: months[d.getMonth()],
        fullDateLabel: `${d.getDate()} de ${months[d.getMonth()]}`
      });
    }
    setDates(days);
    if (days.length > 0) {
      setSelectedDate(days[0].dateStr);
    }
  }, []);

  // Gerar slots de horário com base no barbeiro e na data
  useEffect(() => {
    if (!selectedBarber || !selectedDate) return;

    const allSlots = [
      "09:00", "09:45", "10:30", "11:15", "13:00", "13:45", "14:30", "15:15", "16:00", "16:45", "17:30", "18:15"
    ];

    // Geração determinística de horários ocupados para realismo
    const slots = allSlots.map(time => {
      const charSum = selectedBarber.id.split("").reduce((acc, char) => acc + char.charCodeAt(0), 0);
      const dateSum = selectedDate.split("-").reduce((acc, part) => acc + parseInt(part), 0);
      const timeSum = time.split(":").reduce((acc, part) => acc + parseInt(part), 0);
      const hash = (charSum + dateSum + timeSum) % 4;

      return {
        time,
        isAvailable: hash !== 0 // ~75% de disponibilidade
      };
    });

    setTimeSlots(slots);

    // Selecionar automaticamente o primeiro horário disponível
    const firstAvail = slots.find(s => s.isAvailable);
    if (firstAvail) {
      setSelectedTime(firstAvail.time);
    } else {
      setSelectedTime("");
    }
  }, [selectedBarber, selectedDate]);

  // Alternar serviço selecionado
  const toggleService = (serviceId: string) => {
    setSelectedServices(prev => {
      if (prev.includes(serviceId)) {
        // Garantir que pelo menos um serviço esteja selecionado
        if (prev.length === 1) return prev;
        return prev.filter(id => id !== serviceId);
      } else {
        return [...prev, serviceId];
      }
    });
  };

  // Calcular valor e tempo totais
  const selectedServicesObjects = SERVICES.filter(s => selectedServices.includes(s.id));
  const totalPrice = selectedServicesObjects.reduce((acc, s) => acc + s.price, 0);
  const totalDuration = selectedServicesObjects.reduce((acc, s) => acc + s.duration, 0);

  // Formatar data selecionada legível
  const getSelectedDateLabel = () => {
    const found = dates.find(d => d.dateStr === selectedDate);
    if (!found) return "";
    return `${found.dayOfWeek}, ${found.fullDateLabel}`;
  };

  // Confirmar agendamento
  const handleConfirm = () => {
    if (!selectedTime) {
      alert("Por favor, selecione um horário disponível.");
      return;
    }
    setIsSuccessModalOpen(true);
  };

  // Enviar resumo para WhatsApp
  const handleSendWhatsApp = () => {
    const servicesListText = selectedServicesObjects.map(s => `• ${s.name} (R$ ${s.price.toFixed(2)})`).join("\n");
    const text = `*Agendamento Confirmado - Barber Luxury Club*\n\n` +
      `👤 *Cliente:* ${userName}\n` +
      `💈 *Profissional:* ${selectedBarber.name} (${selectedBarber.role})\n` +
      `📅 *Data:* ${getSelectedDateLabel()}\n` +
      `⏰ *Horário:* ${selectedTime} (${totalDuration} min)\n\n` +
      `💼 *Serviços:* \n${servicesListText}\n\n` +
      `💰 *Valor Total:* R$ ${totalPrice.toFixed(2)}\n\n` +
      `Estou ansioso pelo meu momento VIP! Obrigado.`;

    window.open(`https://api.whatsapp.com/send?text=${encodeURIComponent(text)}`, "_blank");
  };

  // Alteração de Nome
  const handleSaveName = (e: React.FormEvent) => {
    e.preventDefault();
    if (tempName.trim()) {
      setUserName(tempName);
      setIsChangingName(false);
      triggerToast("Nome VIP atualizado com sucesso!");
    }
  };

  // Toast de notificação
  const triggerToast = (msg: string) => {
    setNotificationMsg(msg);
    setShowNotificationToast(true);
    setTimeout(() => {
      setShowNotificationToast(false);
    }, 3000);
  };

  return (
    <div className="flex-1 bg-neutral-950 flex flex-col items-center justify-start overflow-x-hidden min-h-screen text-neutral-100 font-sans antialiased">
      {/* Contêiner Estilo App Nativo Centralizado */}
      <div className="w-full max-w-md min-h-screen bg-neutral-950 flex flex-col relative shadow-[0_0_80px_rgba(0,0,0,0.8)] border-x border-neutral-900/60 pb-32">
        
        {/* Background Aura Faded Gradient (Champagne Soft Glow) */}
        <div className="absolute top-0 left-1/2 -translate-x-1/2 w-72 h-72 bg-amber-500/5 rounded-full blur-[100px] pointer-events-none z-0" />

        {/* Header Superior */}
        <header className="px-6 pt-7 pb-4 flex items-center justify-between z-10 relative">
          <div>
            <div className="flex items-center gap-1.5 group cursor-pointer" onClick={() => { setTempName(userName); setIsChangingName(true); }}>
              <span className="text-[10px] uppercase tracking-widest text-amber-400/80 font-semibold font-mono">Olá, {userName}</span>
              <svg className="w-3 h-3 text-amber-400/60 group-hover:text-amber-400 transition-colors" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M15.232 5.232l3.536 3.536m-2.036-5.036a2.5 2.5 0 113.536 3.536L6.5 21.036H3v-3.572L16.732 3.732z" />
              </svg>
            </div>
            <h1 className="text-2xl font-extrabold tracking-tight text-white mt-0.5 leading-none">
              Agende seu Estilo
            </h1>
          </div>
          
          {/* Sino de Notificação Neumórfico */}
          <button 
            onClick={() => {
              setNotificationActive(false);
              triggerToast("Você não possui novos comunicados VIP.");
            }}
            className="w-10 h-10 rounded-full bg-neutral-900/60 border border-white/5 flex items-center justify-center relative active:scale-90 transition-all cursor-pointer shadow-[3px_3px_8px_rgba(0,0,0,0.7),-3px_-3px_8px_rgba(255,255,255,0.01)] hover:bg-neutral-900"
          >
            <svg className="w-5 h-5 text-neutral-300" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2.2" d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9" />
            </svg>
            {notificationActive && (
              <span className="absolute top-2.5 right-3 w-2 h-2 rounded-full bg-amber-400 animate-pulse" />
            )}
          </button>
        </header>

        {/* Seção 1: Seleção de Barbeiro */}
        <section className="mt-4 z-10 relative">
          <div className="px-6 mb-3 flex items-center justify-between">
            <h2 className="text-xs font-mono uppercase tracking-widest text-neutral-400 font-semibold">1. Profissional</h2>
            <span className="text-[10px] text-amber-400/80 font-medium">Equipe Elite</span>
          </div>

          {/* Slider Horizontal Sem Rolagem Visível */}
          <div className="flex gap-4 overflow-x-auto px-6 pb-2 no-scrollbar scroll-smooth">
            {BARBERS.map((barber) => {
              const isSelected = selectedBarber.id === barber.id;
              return (
                <button
                  key={barber.id}
                  onClick={() => setSelectedBarber(barber)}
                  className="flex flex-col items-center flex-shrink-0 cursor-pointer active:scale-95 transition-all outline-none"
                >
                  {/* Foto com Anel Dourado Neumórfico/Glassmorphic */}
                  <div className={`relative w-16 h-16 rounded-full flex items-center justify-center p-[2px] transition-all duration-300 ${
                    isSelected 
                      ? "bg-gradient-to-tr from-amber-500 via-amber-300 to-amber-600 shadow-[0_0_15px_rgba(251,191,36,0.25)] scale-105" 
                      : "bg-neutral-900 border border-white/5"
                  }`}>
                    <div className="w-full h-full rounded-full overflow-hidden relative bg-neutral-950">
                      <Image
                        src={barber.image}
                        alt={barber.name}
                        width={64}
                        height={64}
                        className="object-cover w-full h-full grayscale-[15%] brightness-95"
                      />
                    </div>
                    
                    {/* Badge de Avaliação */}
                    <div className="absolute -bottom-1 -right-1 bg-neutral-900 border border-white/10 px-1 py-0.5 rounded-full flex items-center gap-0.5 shadow-md">
                      <svg className="w-2 h-2 text-amber-400 fill-amber-400" viewBox="0 0 24 24">
                        <path d="M12 17.27L18.18 21l-1.64-7.03L22 9.24l-7.19-.61L12 2 9.19 8.63 2 9.24l5.46 4.73L5.82 21z"/>
                      </svg>
                      <span className="text-[8px] font-bold text-white font-mono">{barber.rating.toFixed(1)}</span>
                    </div>
                  </div>

                  {/* Nome & Cargo */}
                  <span className={`text-xs font-semibold mt-2.5 transition-colors ${isSelected ? "text-amber-400 font-bold" : "text-neutral-300"}`}>
                    {barber.name.split(" ")[0]}
                  </span>
                  <span className="text-[9px] text-neutral-500 font-medium tracking-tight mt-0.5">
                    {barber.role}
                  </span>
                </button>
              );
            })}
          </div>
        </section>

        {/* Seção 2: Seletor de Data (Calendário Semanal Strip) */}
        <section className="mt-6 z-10 relative">
          <div className="px-6 mb-3 flex items-center justify-between">
            <h2 className="text-xs font-mono uppercase tracking-widest text-neutral-400 font-semibold">2. Data</h2>
            <span className="text-[10px] text-neutral-400 font-mono">{getSelectedDateLabel()}</span>
          </div>

          {/* Faixa Horizontal de Dias */}
          <div className="flex gap-2.5 overflow-x-auto px-6 pb-2 no-scrollbar">
            {dates.map((d) => {
              const isSelected = selectedDate === d.dateStr;
              return (
                <button
                  key={d.dateStr}
                  onClick={() => setSelectedDate(d.dateStr)}
                  className={`flex flex-col items-center justify-center w-[52px] h-[72px] rounded-2xl flex-shrink-0 cursor-pointer transition-all duration-300 outline-none ${
                    isSelected
                      ? "bg-gradient-to-b from-amber-300 to-amber-500 text-neutral-950 font-bold shadow-[0_4px_16px_rgba(251,191,36,0.3)] scale-[1.03]"
                      : "bg-neutral-900/60 border border-white/5 text-neutral-400 active:scale-95 shadow-[inset_1px_1px_1px_rgba(255,255,255,0.02)]"
                  }`}
                >
                  <span className={`text-[10px] uppercase font-semibold font-mono tracking-wider ${isSelected ? "text-neutral-900" : "text-neutral-500"}`}>
                    {d.dayOfWeek}
                  </span>
                  <span className={`text-lg font-extrabold tracking-tighter mt-1 ${isSelected ? "text-neutral-950" : "text-white"}`}>
                    {d.dayOfMonth}
                  </span>
                  <span className={`text-[8px] font-semibold mt-0.5 uppercase font-mono ${isSelected ? "text-neutral-950/70" : "text-neutral-500"}`}>
                    {d.monthStr}
                  </span>
                </button>
              );
            })}
          </div>
        </section>

        {/* Seção 3: Time Slots (Horários) */}
        <section className="mt-6 z-10 relative">
          <div className="px-6 mb-3 flex items-center justify-between">
            <h2 className="text-xs font-mono uppercase tracking-widest text-neutral-400 font-semibold">3. Horário</h2>
            <span className="text-[10px] text-amber-400/80 font-medium">Fuso Local</span>
          </div>

          {/* Grade de 3 Colunas Neumórfica */}
          <div className="grid grid-cols-3 gap-3 px-6">
            {timeSlots.map((slot) => {
              const isSelected = selectedTime === slot.time;
              
              if (!slot.isAvailable) {
                return (
                  <div
                    key={slot.time}
                    className="h-11 rounded-xl bg-neutral-900/20 border border-neutral-900/40 flex items-center justify-center gap-1 opacity-25 cursor-not-allowed"
                  >
                    <svg className="w-3.5 h-3.5 text-neutral-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M12 15v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2zm10-10V7a4 4 0 00-8 0v4h8z" />
                    </svg>
                    <span className="text-xs font-medium font-mono text-neutral-500 line-through">
                      {slot.time}
                    </span>
                  </div>
                );
              }

              return (
                <button
                  key={slot.time}
                  onClick={() => setSelectedTime(slot.time)}
                  className={`h-11 rounded-xl flex items-center justify-center cursor-pointer transition-all duration-300 font-mono text-xs font-bold outline-none border ${
                    isSelected
                      ? "border-amber-400/60 bg-amber-950/15 text-amber-400 shadow-[0_0_15px_rgba(251,191,36,0.18),inset_1px_1px_1px_rgba(255,255,255,0.05)]"
                      : "border-white/5 bg-neutral-900/60 text-neutral-300 hover:bg-neutral-900 active:scale-95 shadow-[inset_1px_1px_1px_rgba(255,255,255,0.02)]"
                  }`}
                >
                  {slot.time}
                </button>
              );
            })}
          </div>
        </section>

        {/* Seção 4: Serviços (Stacked Vertical List) */}
        <section className="mt-6 z-10 relative">
          <div className="px-6 mb-3 flex items-center justify-between">
            <h2 className="text-xs font-mono uppercase tracking-widest text-neutral-400 font-semibold">4. Serviços VIP</h2>
            <span className="text-[10px] text-amber-400/80 font-medium">Múltipla Seleção</span>
          </div>

          <div className="px-6 flex flex-col gap-3">
            {SERVICES.map((service) => {
              const isSelected = selectedServices.includes(service.id);
              return (
                <div
                  key={service.id}
                  onClick={() => toggleService(service.id)}
                  className={`p-4 rounded-2xl border cursor-pointer transition-all duration-300 flex items-start justify-between gap-4 select-none ${
                    isSelected
                      ? "border-amber-400/30 bg-gradient-to-br from-neutral-900 to-neutral-950/80 shadow-[0_4px_20px_rgba(0,0,0,0.4),0_0_10px_rgba(251,191,36,0.03)]"
                      : "border-white/5 bg-neutral-900/40 hover:bg-neutral-900/60 shadow-[inset_1px_1px_1px_rgba(255,255,255,0.02)]"
                  }`}
                >
                  <div className="flex-1">
                    {/* Título e Duração */}
                    <div className="flex items-center gap-2">
                      <h3 className={`text-sm font-bold tracking-tight ${isSelected ? "text-amber-400" : "text-white"}`}>
                        {service.name}
                      </h3>
                      <span className="text-[9px] bg-neutral-800 text-neutral-400 px-1.5 py-0.5 rounded-full font-medium flex items-center gap-0.5">
                        <svg className="w-2.5 h-2.5 text-neutral-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path strokeLinecap="round" strokeLinejoin="round" strokeWidth="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z" />
                        </svg>
                        {service.duration} min
                      </span>
                    </div>

                    {/* Descrição */}
                    <p className="text-[11px] text-neutral-400 mt-1.5 leading-relaxed pr-2">
                      {service.description}
                    </p>
                  </div>

                  {/* Preço e Botão de Rádio / Checkbox customizado */}
                  <div className="flex flex-col items-end justify-between min-h-[48px] flex-shrink-0">
                    <span className="text-sm font-bold text-white font-mono">
                      R$ {service.price.toFixed(2)}
                    </span>
                    
                    {/* Checkbox Dourado */}
                    <div className={`w-5 h-5 rounded-full flex items-center justify-center transition-all duration-300 border ${
                      isSelected
                        ? "bg-gradient-to-tr from-amber-400 to-amber-500 border-amber-400 shadow-[0_0_8px_rgba(251,191,36,0.3)] scale-105"
                        : "border-neutral-700 bg-neutral-950"
                    }`}>
                      {isSelected && (
                        <svg className="w-3.5 h-3.5 text-neutral-950" fill="none" stroke="currentColor" strokeWidth="3" viewBox="0 0 24 24">
                          <path strokeLinecap="round" strokeLinejoin="round" d="M5 13l4 4L19 7" />
                        </svg>
                      )}
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        </section>

        {/* Rodapé Aderente de Ação (Sticky Glassmorphic Bottom Bar) */}
        <footer className="fixed bottom-0 left-0 right-0 z-40 max-w-md mx-auto bg-neutral-950/80 backdrop-blur-xl border-t border-white/5 py-4 px-6 flex items-center justify-between pb-7 shadow-[0_-10px_30px_rgba(0,0,0,0.9)]">
          <div className="flex flex-col">
            <span className="text-[9px] uppercase tracking-wider text-neutral-500 font-semibold font-mono">Total a Pagar</span>
            <div className="flex items-baseline gap-1 mt-0.5">
              <span className="text-[10px] text-amber-400 font-bold">R$</span>
              <span className="text-xl font-extrabold text-white tracking-tight font-mono transition-all duration-300">
                {totalPrice.toFixed(2)}
              </span>
            </div>
            <span className="text-[9px] text-neutral-500 mt-0.5">
              Estimado: {totalDuration} min
            </span>
          </div>

          <button
            onClick={handleConfirm}
            className="bg-gradient-to-r from-amber-500 via-amber-300 to-amber-600 text-neutral-950 font-bold uppercase tracking-wider text-[11px] py-3.5 px-6 rounded-2xl shadow-[0_4px_25px_rgba(251,191,36,0.3)] hover:brightness-110 active:scale-95 transition-all duration-200 cursor-pointer border border-amber-300/30"
          >
            Confirmar Agendamento
          </button>
        </footer>

        {/* Modal de Alteração de Nome */}
        {isChangingName && (
          <div className="fixed inset-0 bg-black/80 backdrop-blur-md z-50 flex items-center justify-center p-6 transition-all duration-300">
            <div className="w-full max-w-xs bg-neutral-900 border border-white/5 rounded-3xl p-6 shadow-2xl relative">
              <h3 className="text-md font-bold text-white tracking-tight mb-2">Identificação VIP</h3>
              <p className="text-xs text-neutral-400 mb-4 leading-normal">Como gostaria de ser chamado para o seu atendimento exclusivo?</p>
              
              <form onSubmit={handleSaveName}>
                <input
                  type="text"
                  value={tempName}
                  onChange={(e) => setTempName(e.target.value)}
                  placeholder="Seu nome"
                  maxLength={25}
                  className="w-full bg-neutral-950 border border-white/5 focus:border-amber-400/50 rounded-xl px-4 py-2.5 text-xs text-white placeholder-neutral-600 outline-none transition-colors mb-4 font-medium shadow-[inset_1px_1px_3px_rgba(0,0,0,0.6)]"
                  autoFocus
                />
                
                <div className="flex gap-2 justify-end">
                  <button
                    type="button"
                    onClick={() => setIsChangingName(false)}
                    className="px-3.5 py-2 text-xs font-semibold text-neutral-400 hover:text-white transition-colors"
                  >
                    Cancelar
                  </button>
                  <button
                    type="submit"
                    className="bg-gradient-to-r from-amber-400 to-amber-500 text-neutral-950 font-bold text-xs px-4 py-2 rounded-xl active:scale-95 transition-all shadow-[0_2px_10px_rgba(251,191,36,0.2)]"
                  >
                    Salvar
                  </button>
                </div>
              </form>
            </div>
          </div>
        )}

        {/* Modal de Agendamento Confirmado com Sucesso */}
        {isSuccessModalOpen && (
          <div className="fixed inset-0 bg-black/90 backdrop-blur-xl z-50 flex items-center justify-center p-5 transition-all duration-300">
            
            {/* Confetes Dourados Animados em CSS Puro */}
            <div className="absolute inset-0 overflow-hidden pointer-events-none z-0">
              {[...Array(24)].map((_, i) => {
                const colors = ["bg-amber-400", "bg-amber-300", "bg-amber-600", "bg-yellow-500", "bg-yellow-600"];
                const color = colors[i % colors.length];
                const left = `${(i * 17) % 100}%`;
                const delay = `${(i * 0.15).toFixed(2)}s`;
                const duration = `${(2.5 + (i * 0.1)).toFixed(2)}s`;
                const scale = (0.5 + (i % 5) * 0.15).toFixed(2);
                
                return (
                  <div
                    key={i}
                    className={`absolute top-0 w-2 h-4 ${color} rounded-sm opacity-85 z-0`}
                    style={{
                      left,
                      transform: `scale(${scale}) rotate(${(i * 45) % 360}deg)`,
                      animation: `fall ${duration} ease-out ${delay} infinite`,
                    }}
                  />
                );
              })}
            </div>

            {/* Estilo CSS para a queda dos confetes */}
            <style jsx global>{`
              @keyframes fall {
                0% {
                  transform: translateY(-20px) rotate(0deg);
                  opacity: 0;
                }
                10% {
                  opacity: 0.9;
                }
                90% {
                  opacity: 0.8;
                }
                100% {
                  transform: translateY(105vh) rotate(720deg);
                  opacity: 0;
                }
              }
            `}</style>

            {/* Card Principal do Ticket de Agendamento */}
            <div className="w-full max-w-sm bg-neutral-900 border border-white/5 rounded-3xl overflow-hidden shadow-2xl relative z-10 flex flex-col items-center">
              
              {/* Header do Ticket */}
              <div className="w-full bg-gradient-to-b from-neutral-900 to-neutral-950/80 p-6 flex flex-col items-center border-b border-neutral-800/40 relative">
                <div className="w-14 h-14 rounded-full bg-amber-400/10 border border-amber-400/20 flex items-center justify-center mb-3.5 shadow-[0_0_20px_rgba(251,191,36,0.1)]">
                  <svg className="w-7 h-7 text-amber-400" fill="none" stroke="currentColor" strokeWidth="2.5" viewBox="0 0 24 24">
                    <path strokeLinecap="round" strokeLinejoin="round" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                  </svg>
                </div>
                <h3 className="text-lg font-extrabold text-white tracking-tight text-center">Reserva de Luxo Confirmada</h3>
                <p className="text-[10px] text-amber-400/80 font-mono uppercase tracking-widest mt-1">Check-in VIP Ativo</p>

                {/* Semicírculos de Ticket nas Laterais */}
                <div className="absolute -bottom-3 -left-3 w-6 w-6 h-6 rounded-full bg-black/90 border-r border-white/5" />
                <div className="absolute -bottom-3 -right-3 w-6 w-6 h-6 rounded-full bg-black/90 border-l border-white/5" />
              </div>

              {/* Corpo do Ticket */}
              <div className="w-full p-6 flex flex-col gap-4 border-b border-dashed border-neutral-800 relative">
                {/* Detalhe do Barbeiro */}
                <div className="flex items-center gap-3 bg-neutral-950/40 border border-white/5 p-3 rounded-2xl">
                  <div className="w-10 h-10 rounded-full overflow-hidden border border-amber-400/30">
                    <Image
                      src={selectedBarber.image}
                      alt={selectedBarber.name}
                      width={40}
                      height={40}
                      className="object-cover w-full h-full grayscale-[10%]"
                    />
                  </div>
                  <div>
                    <span className="text-[8px] uppercase tracking-widest text-neutral-500 font-mono">Profissional</span>
                    <h4 className="text-xs font-bold text-white leading-tight">{selectedBarber.name}</h4>
                    <p className="text-[9px] text-amber-400 font-medium">{selectedBarber.role}</p>
                  </div>
                </div>

                {/* Detalhes de Data e Horário */}
                <div className="grid grid-cols-2 gap-3">
                  <div className="bg-neutral-950/40 border border-white/5 p-3 rounded-2xl flex flex-col">
                    <span className="text-[8px] uppercase tracking-widest text-neutral-500 font-mono">Data</span>
                    <span className="text-xs font-bold text-white mt-1 capitalize leading-tight">
                      {getSelectedDateLabel().split(",")[1]?.trim() || "Hoje"}
                    </span>
                    <span className="text-[9px] text-neutral-400 mt-0.5">
                      {getSelectedDateLabel().split(",")[0]}
                    </span>
                  </div>
                  <div className="bg-neutral-950/40 border border-white/5 p-3 rounded-2xl flex flex-col">
                    <span className="text-[8px] uppercase tracking-widest text-neutral-500 font-mono">Horário</span>
                    <span className="text-xs font-extrabold text-amber-400 mt-1 font-mono leading-tight">
                      {selectedTime}
                    </span>
                    <span className="text-[9px] text-neutral-400 mt-0.5">
                      Duração: {totalDuration} min
                    </span>
                  </div>
                </div>

                {/* Resumo de Serviços */}
                <div className="flex flex-col gap-1.5 mt-1">
                  <span className="text-[8px] uppercase tracking-widest text-neutral-500 font-mono px-1">Serviços Selecionados</span>
                  <div className="max-h-24 overflow-y-auto no-scrollbar flex flex-col gap-1 pr-1">
                    {selectedServicesObjects.map(s => (
                      <div key={s.id} className="flex justify-between items-center text-[11px] bg-neutral-950/20 px-2 py-1.5 rounded-lg border border-white/5">
                        <span className="text-neutral-300 font-medium">{s.name}</span>
                        <span className="text-white font-semibold font-mono">R$ {s.price.toFixed(2)}</span>
                      </div>
                    ))}
                  </div>
                </div>
              </div>

              {/* Rodapé do Ticket com Valor Total e Código de Agendamento */}
              <div className="w-full p-6 flex flex-col items-center bg-neutral-950/40">
                <div className="flex justify-between w-full items-center mb-5">
                  <div>
                    <span className="text-[9px] uppercase tracking-widest text-neutral-500 font-mono">Preço Final</span>
                    <div className="text-lg font-bold text-white mt-0.5 font-mono">R$ {totalPrice.toFixed(2)}</div>
                  </div>
                  <div className="text-right">
                    <span className="text-[9px] uppercase tracking-widest text-neutral-500 font-mono">Código VIP</span>
                    <div className="text-xs font-bold text-amber-400 mt-0.5 font-mono">#B{Math.floor(1000 + Math.random() * 9000)}</div>
                  </div>
                </div>

                {/* Botões de Ação do Modal */}
                <div className="flex flex-col gap-2.5 w-full">
                  <button
                    onClick={handleSendWhatsApp}
                    className="w-full bg-gradient-to-r from-amber-400 to-amber-500 text-neutral-950 font-bold uppercase tracking-wider text-[10px] py-3 rounded-xl shadow-[0_4px_15px_rgba(251,191,36,0.25)] flex items-center justify-center gap-1.5 active:scale-95 transition-all cursor-pointer"
                  >
                    <svg className="w-3.5 h-3.5 fill-current" viewBox="0 0 24 24">
                      <path d="M12.012 2c-5.506 0-9.989 4.478-9.99 9.984a9.96 9.96 0 001.333 4.993L2 22l5.13-1.347a9.96 9.96 0 004.887 1.277h.005c5.505 0 9.988-4.478 9.99-9.985A9.98 9.98 0 0012.012 2zm4.7 13.79c-.258.726-1.503 1.393-2.072 1.488-.567.094-1.29.133-3.69-.824-2.89-1.15-4.733-4.08-4.877-4.272-.144-.192-1.173-1.56-1.173-2.983 0-1.423.746-2.122 1.01-2.4.262-.278.683-.346.942-.346.257 0 .515.003.74.013.232.01.52.013.8.688.29.697.989 2.41 1.076 2.587.087.177.145.385.029.62-.116.236-.174.385-.348.59-.174.205-.366.457-.522.613-.174.175-.357.365-.154.714.203.35.9 1.475 1.93 2.392 1.328 1.183 2.45 1.55 2.793 1.724.342.175.542.146.746-.09.204-.236.87-.992.999-1.332.13-.34.258-.278.516-.183.258.095 1.638.772 1.922.914.284.142.474.212.54.327.064.116.064.67-.193 1.397z"/>
                    </svg>
                    Enviar Para WhatsApp
                  </button>

                  <button
                    onClick={() => {
                      setIsSuccessModalOpen(false);
                      // Resetar seleção de horários para segurança de concorrência
                      setSelectedTime("");
                    }}
                    className="w-full bg-neutral-900 border border-white/5 hover:bg-neutral-800 text-neutral-300 font-bold uppercase tracking-wider text-[10px] py-3 rounded-xl transition-all active:scale-95 cursor-pointer"
                  >
                    Voltar ao Início
                  </button>
                </div>
              </div>

            </div>
          </div>
        )}

        {/* Toast Notificação de Ação */}
        {showNotificationToast && (
          <div className="fixed top-5 left-1/2 -translate-x-1/2 bg-neutral-900/90 border border-amber-400/20 text-white text-xs px-5 py-3 rounded-2xl backdrop-blur-md shadow-xl flex items-center gap-2.5 z-50 animate-bounce duration-300">
            <span className="w-1.5 h-1.5 rounded-full bg-amber-400" />
            <span className="font-semibold text-[11px]">{notificationMsg}</span>
          </div>
        )}

      </div>
    </div>
  );
}
