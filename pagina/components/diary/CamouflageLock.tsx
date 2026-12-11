'use client';

import React, { useState } from 'react';
import { Lock } from 'lucide-react';
import { ambientAudio } from './AmbientMusic';

interface CamouflageLockProps {
  onLock: () => void;
  isDark?: boolean;
}

export function CamouflageLock({ onLock }: CamouflageLockProps) {
  const [animating, setAnimating] = useState(false);

  const handleQuickLock = async () => {
    setAnimating(true);
    // 1. Silencia áudio imediatamente
    try {
      ambientAudio?.stop();
    } catch {}

    // 2. Limpa dados de sessão
    try {
      if (typeof window !== 'undefined') {
        sessionStorage.clear();
        localStorage.removeItem('diary_preview_role');
      }
      await fetch('/api/diary/auth', { method: 'DELETE' });
    } catch {}

    // 3. Retorna imediatamente à tela de bloqueio
    onLock();
  };

  return (
    <button
      onClick={handleQuickLock}
      title="Fechar caderno"
      aria-label="Bloqueio rápido do caderno"
      className={`fixed top-4 right-4 z-50 p-2.5 rounded-full transition-all duration-300 active:scale-95 bg-[#0B142A]/80 hover:bg-[#122044] text-[#E2BC6B] hover:text-[#F8E7B9] border border-[#E2BC6B]/30 backdrop-blur-md shadow-lg shadow-black/40 ${
        animating ? 'opacity-30 scale-90' : 'opacity-85 hover:opacity-100'
      }`}
    >
      <Lock className="w-4 h-4 stroke-[1.75]" />
    </button>
  );
}
