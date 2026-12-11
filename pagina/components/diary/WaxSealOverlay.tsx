'use client';

import React, { useState } from 'react';
import { playWaxSealSound } from './DiarySoundEffects';
import { DiaryRole } from '@/lib/diary-types';

interface WaxSealOverlayProps {
  authorRole: DiaryRole;
  title?: string | null;
  dateStr: string;
  hasAudio?: boolean;
  onUnseal: () => void;
}

export function WaxSealOverlay({
  authorRole,
  title,
  dateStr,
  hasAudio = false,
  onUnseal,
}: WaxSealOverlayProps) {
  const [isBreaking, setIsBreaking] = useState(false);
  const isOwner = authorRole === 'owner';

  const handleBreak = () => {
    if (isBreaking) return;
    setIsBreaking(true);
    playWaxSealSound();

    setTimeout(() => {
      onUnseal();
    }, 950);
  };

  return (
    <div
      onClick={handleBreak}
      className={`absolute inset-0 z-20 flex flex-col items-center justify-center p-6 cursor-pointer select-none rounded-3xl overflow-hidden transition-all duration-700 ${
        isBreaking ? 'opacity-0 scale-105 pointer-events-none' : 'opacity-100'
      }`}
      style={{
        background: 'linear-gradient(145deg, rgba(8, 16, 36, 0.96) 0%, rgba(13, 26, 56, 0.98) 100%)',
        boxShadow: 'inset 0 0 60px rgba(5, 10, 24, 0.8), 0 25px 60px rgba(0, 0, 0, 0.6)',
        backdropFilter: 'blur(16px)',
      }}
    >
      {/* Linhas de dobra do envelope em estilo clássico */}
      <div className="absolute inset-x-8 top-0 h-40 border-b border-[#E2BC6B]/15 pointer-events-none transform -skew-y-3 opacity-40" />
      <div className="absolute inset-x-8 bottom-0 h-40 border-t border-[#E2BC6B]/15 pointer-events-none transform skew-y-3 opacity-40" />

      {/* Brilho suave celestial de fundo */}
      <div
        className={`absolute w-72 h-72 rounded-full blur-3xl pointer-events-none transition-all duration-700 ${
          isBreaking ? 'scale-150 opacity-80' : 'opacity-30'
        }`}
        style={{
          background: isOwner
            ? 'radial-gradient(circle, rgba(226, 188, 107, 0.4) 0%, transparent 70%)'
            : 'radial-gradient(circle, rgba(165, 200, 255, 0.4) 0%, transparent 70%)',
        }}
      />

      {/* Metadados da Carta no Envelope */}
      <div className="text-center z-10 mb-8 max-w-xs">
        <span
          className={`inline-block text-[11px] font-mono tracking-widest uppercase px-3 py-1 rounded-full border mb-3 ${
            isOwner
              ? 'text-[#E2BC6B] border-[#E2BC6B]/30 bg-[#E2BC6B]/10'
              : 'text-[#A5C8FF] border-[#A5C8FF]/30 bg-[#A5C8FF]/10'
          }`}
        >
          {isOwner ? '✨ Carta da Estrela' : '🌙 Carta da Lua'}
        </span>
        <h3 className="font-serif text-xl sm:text-2xl text-[#F2ECE1] line-clamp-2 leading-relaxed">
          {title || 'Página do nosso caderno'}
        </h3>
        <p className="font-mono text-xs text-[#94A3B8]/80 mt-1">
          {dateStr}
        </p>
        {hasAudio && (
          <span className="inline-flex items-center gap-1.5 mt-3 px-3 py-1 rounded-full text-[11px] font-serif bg-[#E2BC6B]/15 text-[#E2BC6B] border border-[#E2BC6B]/35 animate-pulse">
            🎙️ Contém mensagem de voz
          </span>
        )}
      </div>

      {/* Selo de Cera 3D */}
      <div className="relative z-10 group">
        {/* Halo de hover */}
        <div
          className={`absolute -inset-4 rounded-full blur-md transition-opacity duration-500 opacity-60 group-hover:opacity-100 ${
            isOwner ? 'bg-[#E2BC6B]/30' : 'bg-[#A5C8FF]/30'
          }`}
        />

        {/* Corpo do Selo de Cera com Borda Orgânica */}
        <div
          className={`relative w-28 h-28 sm:w-32 sm:h-32 rounded-full flex items-center justify-center transition-transform duration-300 transform group-hover:scale-105 active:scale-95 ${
            isBreaking ? 'scale-125' : ''
          }`}
          style={{
            background: isOwner
              ? 'radial-gradient(circle at 35% 35%, #C29B48 0%, #8A651E 55%, #543E10 100%)'
              : 'radial-gradient(circle at 35% 35%, #88AEE8 0%, #3B6DB3 55%, #18335D 100%)',
            boxShadow: isOwner
              ? '0 12px 30px rgba(0, 0, 0, 0.7), inset 0 2px 4px rgba(255, 255, 255, 0.4), inset 0 -3px 6px rgba(0, 0, 0, 0.6)'
              : '0 12px 30px rgba(0, 0, 0, 0.7), inset 0 2px 4px rgba(255, 255, 255, 0.5), inset 0 -3px 6px rgba(0, 0, 0, 0.6)',
            border: isOwner
              ? '3px solid rgba(226, 188, 107, 0.4)'
              : '3px solid rgba(165, 200, 255, 0.4)',
          }}
        >
          {/* Anel interno gravado na cera */}
          <div
            className="w-20 h-20 sm:w-24 sm:h-24 rounded-full flex items-center justify-center border-2 border-dashed opacity-75"
            style={{
              borderColor: isOwner ? 'rgba(84, 62, 16, 0.8)' : 'rgba(24, 51, 93, 0.8)',
            }}
          >
            {/* Monograma ou Símbolo em Baixo-Relevo */}
            <span
              className="text-3xl sm:text-4xl filter drop-shadow-[0_2px_2px_rgba(0,0,0,0.6)] select-none"
            >
              {isOwner ? '✨' : '🌙'}
            </span>
          </div>

          {/* Rachadura de quebra animada quando acionado */}
          {isBreaking && (
            <div className="absolute inset-0 flex items-center justify-center pointer-events-none">
              <div
                className="w-1 h-full bg-white/90 transform rotate-12 blur-[0.5px] animate-pulse"
                style={{
                  boxShadow: '0 0 10px #FFFFFF, 0 0 20px #E2BC6B',
                }}
              />
            </div>
          )}
        </div>
      </div>

      {/* Instrução poética de deslacre */}
      <div className="z-10 mt-8 text-center">
        <p className="font-serif italic text-xs sm:text-sm text-[#F2ECE1]/80 tracking-wide">
          Carta lacrada com afeto
        </p>
        <p className="font-mono text-[10px] tracking-widest uppercase text-[#94A3B8]/70 mt-1 animate-pulse">
          Toque no selo para romper o lacre
        </p>
      </div>
    </div>
  );
}

