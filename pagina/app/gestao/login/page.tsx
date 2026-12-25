import { Login } from "@/components/imobgrowth/app/LoginScreen";

export default function Page() {
  return (
    <Login
      home="/gestao"
      headline={["SUA OPERAÇÃO", "EM UM PAINEL"]}
      tagline="Clientes, financeiro, planejamento e infraestrutura do ImobGrowth em um só lugar."
    />
  );
}
