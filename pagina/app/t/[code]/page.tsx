import { redirect } from "next/navigation";
import Link from "next/link";

const API_URL =
  process.env.FLOWOS_API_URL ||
  process.env.NEXT_PUBLIC_FLOWOS_API_URL ||
  "https://api.fgaos.com.br";

export const dynamic = "force-dynamic";

export default async function NfcTagRedirectPage({
  params,
  searchParams,
}: {
  params: Promise<{ code: string }>;
  searchParams: Promise<{ source?: string }>;
}) {
  const { code } = await params;
  const { source } = await searchParams;
  const cleanCode = encodeURIComponent(code.trim().toUpperCase());
  const srcQuery = source ? `?source=${encodeURIComponent(source)}` : "";

  let data: {
    status?: string;
    code?: string;
    label?: string;
    slug?: string;
    directMode?: boolean;
    directUrl?: string;
  } | null = null;

  try {
    const res = await fetch(`${API_URL}/api/bioflow/public/tag/${cleanCode}${srcQuery}`, {
      cache: "no-store",
    });
    if (res.ok) {
      data = await res.json();
    }
  } catch {
    // Fallback UI below
  }

  if (data?.status === "active") {
    if (data.directMode && data.directUrl) {
      redirect(data.directUrl);
    }
    if (data.slug) {
      const src = source === "qr" ? "qr" : "nfc";
      redirect(`/bio/${data.slug}?tag=${cleanCode}&source=${src}`);
    }
  }

  return (
    <main className="min-h-screen bg-[#0B0D13] text-white flex items-center justify-center p-6">
      <div className="max-w-md w-full rounded-3xl border border-white/10 bg-[#141722] p-8 text-center shadow-2xl">
        <div className="mx-auto mb-5 flex h-16 w-16 items-center justify-center rounded-2xl bg-violet-500/15 border border-violet-500/30 text-2xl">
          📡
        </div>
        <span className="inline-block rounded-full bg-violet-500/15 px-3 py-1 text-xs font-semibold tracking-wider text-violet-300 uppercase">
          Plaquinha {data?.code || code.toUpperCase()}
        </span>
        <h1 className="mt-4 text-2xl font-bold tracking-tight">
          {data?.status === "paused"
            ? "Plaquinha temporariamente pausada"
            : "Plaquinha pronta para ativação"}
        </h1>
        <p className="mt-2 text-sm text-zinc-400 leading-relaxed">
          {data?.status === "paused"
            ? "O proprietário pausou o redirecionamento desta plaquinha no BioFlow."
            : "Abra o aplicativo BioFlow, vá em Plaquinhas NFC e vincule o código acima ao seu BioSite em segundos."}
        </p>
        <div className="mt-6 flex flex-col gap-3">
          <Link
            href="https://triforce.fgaos.com.br"
            className="inline-flex items-center justify-center rounded-xl bg-violet-600 px-5 py-3 text-sm font-semibold text-white hover:bg-violet-500 transition"
          >
            Abrir BioFlow
          </Link>
        </div>
      </div>
    </main>
  );
}
