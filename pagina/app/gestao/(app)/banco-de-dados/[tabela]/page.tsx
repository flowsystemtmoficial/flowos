import { DatabaseScreen } from "@/components/gestao/DatabaseScreen";

export const metadata = { title: "Banco de dados" };

export default async function Page({ params }: { params: Promise<{ tabela: string }> }) {
  const { tabela } = await params;
  // A chave zera busca, ordem e página ao trocar de tabela.
  return <DatabaseScreen key={tabela} table={tabela} />;
}
