import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Acessar Conta",
  description: "Acompanhe sua inscrição e pagamento Pix do OPEN ITAPIPOCA.",
};

export default function LoginLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <>{children}</>;
}
