import barber1 from "@/assets/barber-1.jpg";
import barber2 from "@/assets/barber-2.jpg";
import barber3 from "@/assets/barber-3.jpg";

export type Service = {
  id: string;
  name: string;
  description: string;
  duration: string;
  price: string;
};

export const services: Service[] = [
  {
    id: "corte",
    name: "Corte Clássico",
    description: "Tesoura e máquina, finalização com pomada e toalha quente.",
    duration: "45 min",
    price: "R$ 70",
  },
  {
    id: "barba",
    name: "Barba Navalhada",
    description: "Toalha quente, óleo, navalha e bálsamo calmante.",
    duration: "30 min",
    price: "R$ 55",
  },
  {
    id: "combo",
    name: "Combo Cavalheiro",
    description: "Corte completo + barba navalhada com ritual de finalização.",
    duration: "1h 15 min",
    price: "R$ 110",
  },
  {
    id: "degrade",
    name: "Degradê Navalhado",
    description: "Transições milimétricas com acabamento na navalha.",
    duration: "50 min",
    price: "R$ 85",
  },
  {
    id: "sobrancelha",
    name: "Sobrancelha",
    description: "Design masculino discreto, na pinça e navalha.",
    duration: "15 min",
    price: "R$ 30",
  },
  {
    id: "pigmentacao",
    name: "Pigmentação",
    description: "Preenchimento de falhas na barba e no contorno do corte.",
    duration: "40 min",
    price: "R$ 90",
  },
];

export type Barber = {
  id: string;
  name: string;
  role: string;
  specialty: string;
  image: string;
};

export const barbers: Barber[] = [
  {
    id: "rafael",
    name: "Rafael Duarte",
    role: "Master Barber",
    specialty: "Cortes clássicos e barba na navalha",
    image: barber1,
  },
  {
    id: "caio",
    name: "Caio Ribeiro",
    role: "Fade Specialist",
    specialty: "Degradês milimétricos e freestyle",
    image: barber2,
  },
  {
    id: "lia",
    name: "Lia Moraes",
    role: "Style Director",
    specialty: "Texturização e cortes autorais",
    image: barber3,
  },
];

export const timeSlots = [
  "09:00",
  "09:45",
  "10:30",
  "11:15",
  "13:00",
  "13:45",
  "14:30",
  "15:15",
  "16:00",
  "16:45",
  "17:30",
  "18:15",
  "19:00",
  "19:45",
];

/** Horários simulados como ocupados (protótipo, sem backend). */
export const bookedSlots = ["10:30", "13:45", "16:00", "19:00"];

export const testimonials = [
  {
    name: "André Lopes",
    text: "Melhor degradê que já fiz na vida. Ambiente impecável e atendimento no horário marcado.",
    since: "Cliente desde 2021",
  },
  {
    name: "Vitor Nunes",
    text: "A barba na navalha com toalha quente virou meu ritual de sexta. Nunca mais mudo de barbearia.",
    since: "Cliente desde 2019",
  },
  {
    name: "Marcelo Sá",
    text: "Agendei em trinta segundos e fui recebido com café. Detalhe faz diferença, e aqui tem detalhe.",
    since: "Cliente desde 2023",
  },
];