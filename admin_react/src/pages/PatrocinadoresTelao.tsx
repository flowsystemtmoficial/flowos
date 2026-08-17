import { useEffect, useState } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { AnimatePresence, motion } from "framer-motion";
import { Loader2 } from "lucide-react";

const ROTATE_MS = 6000;
const REFRESH_MS = 30000;

import { useCtDomain } from "@/hooks/use-ct-domain";

interface PatrocinadoresTelaoProps {
  subdomain?: string;
  customDomain?: string;
}

export default function PatrocinadoresTelao(props: PatrocinadoresTelaoProps = {}) {
  const domainInfo = useCtDomain();
  const subdomain = props.subdomain ?? domainInfo.subdomain;
  const customDomain =
    props.customDomain ?? (domainInfo.isCustom ? domainInfo.subdomain : undefined);
  const [index, setIndex] = useState(0);
  const [, setRefreshKey] = useState(0);

  const unidade = useQuery(
    api.cts.getByDomain,
    customDomain
      ? { domain: customDomain, isCustom: true, minimal: true }
      : subdomain
        ? { domain: subdomain, minimal: true }
        : "skip",
  );

  const sponsors = useQuery(api.sponsors.listForTv, unidade ? { ctId: unidade._id } : "skip");

  const handlePrev = () => {
    if (!sponsors?.length) return;
    setIndex((i) => (i - 1 + sponsors.length) % sponsors.length);
  };

  const handleNext = () => {
    if (!sponsors?.length) return;
    setIndex((i) => (i + 1) % sponsors.length);
  };

  useEffect(() => {
    const timer = setInterval(() => setRefreshKey((k) => k + 1), REFRESH_MS);
    return () => clearInterval(timer);
  }, []);

  useEffect(() => {
    if (!sponsors?.length) return;
    const timer = setInterval(() => {
      setIndex((i) => (i + 1) % sponsors.length);
    }, ROTATE_MS);
    return () => clearInterval(timer);
  }, [sponsors?.length, index]);

  useEffect(() => {
    if (sponsors?.length) {
      setIndex((i) => (i >= sponsors.length ? 0 : i));
    }
  }, [sponsors?.length]);

  if (unidade === undefined || sponsors === undefined) {
    return (
      <div className="h-screen w-screen flex items-center justify-center bg-[#0B0D0F]">
        <Loader2 className="w-12 h-12 animate-spin text-orange-500" />
      </div>
    );
  }

  if (unidade === null) {
    return (
      <div className="h-screen w-screen flex items-center justify-center bg-[#0B0D0F] text-white">
        Unidade não encontrado
      </div>
    );
  }

  const current = sponsors?.[index];

  return (
    <div className="h-screen w-screen overflow-hidden bg-[#0B0D0F] text-white relative select-none">
      <div className="absolute top-6 left-6 flex items-center gap-3 z-20 bg-black/50 backdrop-blur-md px-4 py-2.5 rounded-xl border border-white/10 shadow-xl">
        {unidade.logo && (
          <img src={unidade.logo} alt={unidade.name} className="h-8 object-contain" />
        )}
        <span className="font-black uppercase tracking-wider text-xs text-white">
          {unidade.name}
        </span>
      </div>

      <div className="absolute inset-0 flex items-center justify-center">
        {!current || sponsors.length === 0 ? (
          <p className="text-zinc-500 text-xl uppercase tracking-widest">Patrocinadores</p>
        ) : (
          <AnimatePresence mode="wait">
            <motion.div
              key={current._id}
              initial={{ opacity: 0, scale: 0.95 }}
              animate={{ opacity: 1, scale: 1 }}
              exit={{ opacity: 0, scale: 1.05 }}
              transition={{ duration: 0.6 }}
              className="w-full h-full flex items-center justify-center"
            >
              {(current as any).tvLogoUrl || current.logoUrl ? (
                <div className="relative w-full h-full flex items-center justify-center overflow-hidden">
                  {/* Efeito de iluminação/desfoque de fundo com a própria imagem */}
                  <img
                    src={(current as any).tvLogoUrl || current.logoUrl}
                    alt=""
                    className="absolute inset-0 w-full h-full object-cover blur-3xl opacity-15 scale-110 pointer-events-none"
                  />
                  {/* Imagem principal centralizada e sem cortes, aproveitando o tamanho máximo disponível */}
                  <img
                    src={(current as any).tvLogoUrl || current.logoUrl}
                    alt={current.name}
                    className="relative z-10 w-full h-full object-contain drop-shadow-[0_15px_30px_rgba(0,0,0,0.6)]"
                  />
                </div>
              ) : (
                <div className="flex flex-col items-center justify-center p-12">
                  <span className="text-6xl font-black text-center tracking-wide uppercase">
                    {current.name}
                  </span>
                </div>
              )}
            </motion.div>
          </AnimatePresence>
        )}
      </div>

      {/* Áreas de toque nas laterais para navegar */}
      {sponsors && sponsors.length > 1 && (
        <>
          <button
            type="button"
            onClick={handlePrev}
            className="absolute left-0 top-0 bottom-0 w-[15vw] z-30 cursor-pointer flex items-center justify-start pl-6 group focus:outline-none"
            aria-label="Patrocinador anterior"
          >
            <div className="p-3 rounded-full bg-black/40 border border-white/10 opacity-0 group-hover:opacity-100 transition-opacity duration-200">
              <svg
                xmlns="http://www.w3.org/2000/svg"
                width="24"
                height="24"
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                strokeWidth="2"
                strokeLinecap="round"
                strokeLinejoin="round"
                className="text-white"
              >
                <path d="m15 18-6-6 6-6" />
              </svg>
            </div>
          </button>

          <button
            type="button"
            onClick={handleNext}
            className="absolute right-0 top-0 bottom-0 w-[15vw] z-30 cursor-pointer flex items-center justify-end pr-6 group focus:outline-none"
            aria-label="Próximo patrocinador"
          >
            <div className="p-3 rounded-full bg-black/40 border border-white/10 opacity-0 group-hover:opacity-100 transition-opacity duration-200">
              <svg
                xmlns="http://www.w3.org/2000/svg"
                width="24"
                height="24"
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                strokeWidth="2"
                strokeLinecap="round"
                strokeLinejoin="round"
                className="text-white"
              >
                <path d="m9 18 6-6-6-6" />
              </svg>
            </div>
          </button>
        </>
      )}

      {sponsors && sponsors.length > 1 && (
        <div className="absolute bottom-8 left-0 right-0 flex justify-center gap-2">
          {sponsors.map((_, i) => (
            <div
              key={i}
              className={`h-1.5 rounded-full transition-all ${
                i === index ? "w-8 bg-orange-500" : "w-1.5 bg-zinc-700"
              }`}
            />
          ))}
        </div>
      )}

      <div className="absolute bottom-6 right-6 text-[9px] uppercase tracking-[0.2em] text-white/70 z-20 bg-black/50 backdrop-blur-md px-3 py-1.5 rounded-full border border-white/10 shadow-xl font-bold">
        Apoie nosso Unidade
      </div>

      {/* Contêiner oculto para forçar o pré-carregamento de todas as imagens no cache do navegador */}
      <div className="hidden" aria-hidden="true">
        {sponsors?.map((sponsor) => {
          const url = (sponsor as any).tvLogoUrl || sponsor.logoUrl;
          return url ? <img key={sponsor._id} src={url} alt="" /> : null;
        })}
      </div>
    </div>
  );
}
