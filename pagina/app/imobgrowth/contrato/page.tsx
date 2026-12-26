import type { Metadata, Viewport } from "next";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";
import { Footer, Header } from "@/components/imobgrowth/landing/shared";
import { fetchImobTerms } from "@/lib/imobgrowth";

const title = "Termo de adesão · ImobGrowth";
const description = "Termo de adesão e licença de uso do ImobGrowth.";

export const metadata: Metadata = {
  metadataBase: new URL(IMOB_SITE_URL),
  title,
  description,
  alternates: { canonical: "/contrato" },
};

export const viewport: Viewport = { themeColor: "#070A14" };

export const dynamic = "force-dynamic";

export default async function Page() {
  const terms = await fetchImobTerms();
  return (
    <div className="min-h-screen bg-[#070A14] text-white">
      <Header />
      <main className="mx-auto max-w-3xl px-5 pb-20 pt-32">
        <h1 className="text-3xl font-black">Termo de adesão</h1>
        {terms ? (
          <>
            <p className="mt-2 text-sm text-white/50">
              Versão {terms.version}. A confirmação é feita pelo gestor da conta, dentro do aplicativo.
            </p>
            <div className="mt-8 whitespace-pre-wrap text-sm leading-7 text-white/75">{terms.text}</div>
          </>
        ) : (
          <p className="mt-6 text-white/60">Não foi possível carregar o termo agora. Tente novamente em instantes.</p>
        )}
      </main>
      <Footer />
    </div>
  );
}
