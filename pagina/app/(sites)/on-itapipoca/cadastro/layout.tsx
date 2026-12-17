import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Criar Conta de Atleta",
  description: "Faça seu cadastro de atleta no OPEN ITAPIPOCA e garanta sua vaga.",
};

export default function CadastroLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <>{children}</>;
}
