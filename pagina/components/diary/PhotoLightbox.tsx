'use client';

import React, { useEffect, useState } from 'react';
import { X, ZoomIn, ZoomOut, RotateCcw } from 'lucide-react';

interface PhotoLightboxProps {
  imageUrl: string | null;
  title?: string | null;
  dateStr?: string;
  isOpen: boolean;
  onClose: () => void;
}

export function PhotoLightbox({
  imageUrl,
  title,
  dateStr,
  isOpen,
  onClose,
}: PhotoLightboxProps) {
  const [scale, setScale] = useState(1);

  useEffect(() => {
    if (isOpen) {
      setScale(1);
      const handleKeyDown = (e: KeyboardEvent) => {
        if (e.key === 'Escape') onClose();
      };
      window.addEventListener('keydown', handleKeyDown);
      return () => window.removeEventListener('keydown', handleKeyDown);
    }
  }, [isOpen, onClose]);

  if (!isOpen || !imageUrl) return null;

  const zoomIn = (e: React.MouseEvent) => {
    e.stopPropagation();
    setScale((prev) => Math.min(prev + 0.3, 3));
  };

  const zoomOut = (e: React.MouseEvent) => {
    e.stopPropagation();
    setScale((prev) => Math.max(prev - 0.3, 0.8));
  };

  const resetZoom = (e: React.MouseEvent) => {
    e.stopPropagation();
    setScale(1);
  };

  return (
    <div
      onClick={onClose}
      className="fixed inset-0 z-50 flex flex-col items-center justify-center p-4 sm:p-6 bg-[#050A18]/95 backdrop-blur-2xl transition-all duration-300 animate-in fade-in"
    >
      {/* Barra de Controles Superior */}
      <div
        onClick={(e) => e.stopPropagation()}
        className="absolute top-4 inset-x-4 max-w-2xl mx-auto flex items-center justify-between z-10 p-3 rounded-2xl bg-[#0B142A]/80 border border-[#E2BC6B]/20 backdrop-blur-md shadow-2xl"
      >
        <div className="flex-1 min-w-0 pr-4">
          <p className="font-serif text-sm text-[#F2ECE1] truncate">
            {title || 'Fotografia da Memória'}
          </p>
          {dateStr && (
            <p className="font-mono text-[10px] text-[#94A3B8]">
              {dateStr}
            </p>
          )}
        </div>

        <div className="flex items-center gap-1.5">
          <button
            onClick={zoomIn}
            className="p-2 rounded-xl text-[#94A3B8] hover:text-[#E2BC6B] hover:bg-[#122044] transition-all"
            title="Aproximar"
          >
            <ZoomIn className="w-4 h-4" />
          </button>
          <button
            onClick={zoomOut}
            className="p-2 rounded-xl text-[#94A3B8] hover:text-[#E2BC6B] hover:bg-[#122044] transition-all"
            title="Afastar"
          >
            <ZoomOut className="w-4 h-4" />
          </button>
          {scale !== 1 && (
            <button
              onClick={resetZoom}
              className="p-2 rounded-xl text-[#94A3B8] hover:text-[#E2BC6B] hover:bg-[#122044] transition-all"
              title="Restaurar tamanho"
            >
              <RotateCcw className="w-4 h-4" />
            </button>
          )}
          <div className="h-4 w-px bg-[#E2BC6B]/20 mx-1" />
          <button
            onClick={onClose}
            className="p-2 rounded-xl text-[#94A3B8] hover:text-rose-400 hover:bg-[#122044] transition-all"
            title="Fechar (Esc)"
          >
            <X className="w-5 h-5" />
          </button>
        </div>
      </div>

      {/* Imagem Central */}
      <div
        onClick={(e) => e.stopPropagation()}
        className="relative max-w-full max-h-[82vh] flex items-center justify-center overflow-hidden transition-transform duration-200"
      >
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src={imageUrl}
          alt={title || 'Foto da memória'}
          style={{ transform: `scale(${scale})` }}
          className="max-w-[92vw] max-h-[80vh] object-contain rounded-2xl shadow-[0_20px_50px_rgba(0,0,0,0.8)] border-2 border-[#E2BC6B]/30 transition-transform duration-200 cursor-grab active:cursor-grabbing"
        />
      </div>

      {/* Dica de toque no rodapé */}
      <p className="absolute bottom-4 text-center font-mono text-[11px] text-[#94A3B8]/60 pointer-events-none">
        Toque fora da imagem ou pressione Esc para fechar
      </p>
    </div>
  );
}

