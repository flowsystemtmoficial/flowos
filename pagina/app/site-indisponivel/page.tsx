import Link from "next/link";

export default function SiteIndisponivelPage() {
  return (
    <div className="min-h-screen bg-[#06070a] text-white flex items-center justify-center px-6">
      <div className="max-w-md w-full rounded-3xl bg-white/[0.03] border border-white/10 p-8 text-center space-y-5">
        <div className="mx-auto w-14 h-14 rounded-2xl bg-red-500/15 border border-red-500/30 flex items-center justify-center text-2xl">
          ⏸️
        </div>
        <div className="space-y-2">
          <h1 className="text-2xl font-black tracking-tight">
            Site temporariamente indisponível
          </h1>
          <p className="text-sm text-slate-400 leading-relaxed">
            Esta página foi desativada pelo administrador. Entre em contato com o suporte caso precise reativar o acesso.
          </p>
        </div>
        <Link
          href="/"
          className="inline-flex items-center justify-center px-5 py-2.5 rounded-xl bg-white/10 hover:bg-white/15 text-xs font-bold uppercase tracking-wider text-white transition-colors"
        >
          Voltar ao início
        </Link>
      </div>
    </div>
  );
}
