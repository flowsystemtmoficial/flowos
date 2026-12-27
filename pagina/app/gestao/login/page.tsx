import { Login } from "@/components/imobgrowth/app/LoginScreen";
import { serverProduct } from "@/lib/gestao/server-product";

export default async function Page() {
  const { name } = await serverProduct();
  return (
    <Login
      home="/gestao"
      headline={["SUA OPERAÇÃO", "EM UM PAINEL"]}
      tagline={`Clientes, financeiro, planejamento e infraestrutura do ${name} em um só lugar.`}
    />
  );
}
