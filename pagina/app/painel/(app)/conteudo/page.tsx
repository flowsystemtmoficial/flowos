import { redirect } from "next/navigation";

// "Blog e medição" virou uma aba de "Meu site"; o endereço antigo continua valendo.
export default function ContentPage() {
  redirect("/painel/site?aba=blog");
}
