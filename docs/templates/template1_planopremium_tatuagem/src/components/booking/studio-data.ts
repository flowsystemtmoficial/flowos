import artist1 from "@/assets/artist-1.jpg";
import artist2 from "@/assets/artist-2.jpg";
import artist3 from "@/assets/artist-3.jpg";
import work1 from "@/assets/work-1.jpg";
import work2 from "@/assets/work-2.jpg";
import work3 from "@/assets/work-3.jpg";
import work4 from "@/assets/work-4.jpg";
import work5 from "@/assets/work-5.jpg";
import work6 from "@/assets/work-6.jpg";

export const artists = [
  {
    id: "rafa",
    name: "Rafa Corvo",
    style: "Blackwork / Geométrico",
    image: artist1,
    bio: "Linhas pesadas e composições simétricas. 12 anos de agulha.",
  },
  {
    id: "nina",
    name: "Nina Vega",
    style: "Fine line / Botânico",
    image: artist2,
    bio: "Traço fino, delicado e cicatrização impecável.",
  },
  {
    id: "boris",
    name: "Boris Kane",
    style: "Old school / Realismo P&B",
    image: artist3,
    bio: "Clássico americano com sombreado profundo.",
  },
] as const;

export const styles = [
  { id: "blackwork", label: "Blackwork" },
  { id: "fineline", label: "Fine line" },
  { id: "oldschool", label: "Old school" },
  { id: "realismo", label: "Realismo P&B" },
  { id: "japones", label: "Japonês" },
  { id: "ornamental", label: "Ornamental" },
] as const;

export const timeSlots = [
  "10:00",
  "11:30",
  "13:00",
  "14:30",
  "16:00",
  "17:30",
  "19:00",
];

export const gallery = [
  { src: work1, alt: "Tatuagem blackwork geométrica no antebraço" },
  { src: work2, alt: "Tatuagem fine line botânica no ombro" },
  { src: work3, alt: "Tatuagem old school de adaga e rosa na panturrilha" },
  { src: work4, alt: "Tatuagem de retrato em realismo preto e cinza nas costas" },
  { src: work5, alt: "Braço fechado em estilo japonês com ondas e carpas" },
  { src: work6, alt: "Mandala ornamental em dotwork na mão" },
];