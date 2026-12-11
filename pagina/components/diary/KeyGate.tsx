'use client';

import React, { useState } from 'react';
import { KeyRound, ArrowRight, BookOpen } from 'lucide-react';
import { StarrySkyBackground } from './StarrySkyBackground';

interface KeyGateProps {
  onSuccess: (role: 'owner' | 'partner' | 'author' | 'reader') => void;
}

export function KeyGate({ onSuccess }: KeyGateProps) {
  const [key, setKey] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!key.trim() || loading) return;

    setLoading(true);
    setError(null);

    try {
      const res = await fetch('/api/diary/auth', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ key: key.trim() }),
      });

      const data = await res.json();
      if (!res.ok || !data.role) {
        setError(data.error || 'Chave incorreta');
        setLoading(false);
        return;
      }

      onSuccess(data.role);
    } catch {
      setError('Não foi possível verificar a chave');
      setLoading(false);
    }
  };

  return (
    <div className="min-h-screen w-full flex items-center justify-center p-6 bg-[#050A18] text-[#F2ECE1] selection:bg-[#E2BC6B]/25 relative overflow-hidden">
      {/* Céu Estrelado Animado (Van Gogh) */}
      <StarrySkyBackground />

      <main className="w-full max-w-sm flex flex-col items-center relative z-10 p-7 sm:p-8 rounded-2xl bg-[#0B142A]/86 backdrop-blur-md border border-[#E2BC6B]/25 shadow-[0_16px_50px_rgba(0,0,0,0.6)]">
        {/* Ícone de encadernação clássica com brilho suave dourado */}
        <div className="w-12 h-12 rounded-full border border-[#E2BC6B]/30 bg-[#122044]/70 flex items-center justify-center mb-5 shadow-[0_0_20px_rgba(226,188,107,0.15)] text-[#E2BC6B]">
          <BookOpen className="w-5 h-5 stroke-[1.5]" />
        </div>

        {/* Título editorial e discreto */}
        <h1 className="font-serif text-2xl tracking-wide text-[#F2ECE1] mb-1.5 font-normal text-center">
          Caderno de Notas
        </h1>
        <p className="text-[11px] uppercase tracking-[0.25em] text-[#E2BC6B]/90 mb-7 font-mono text-center">
          Acesso Reservado
        </p>

        {/* Formulário de Chave Única */}
        <form onSubmit={handleSubmit} className="w-full space-y-4">
          <div className="relative">
            <input
              type="password"
              value={key}
              onChange={(e) => {
                setKey(e.target.value);
                if (error) setError(null);
              }}
              placeholder="Digite a chave..."
              autoFocus
              disabled={loading}
              className={`w-full px-4 py-3.5 pr-12 rounded-xl bg-[#070D1E]/90 border text-[#F2ECE1] placeholder-[#64748B] text-sm tracking-wider focus:outline-hidden transition-all duration-200 shadow-inner ${
                error
                  ? 'border-rose-400 ring-2 ring-rose-400/20'
                  : 'border-[#1E2E52] focus:border-[#E2BC6B] focus:ring-2 focus:ring-[#E2BC6B]/25'
              }`}
            />
            <button
              type="submit"
              disabled={loading || !key.trim()}
              className="absolute right-2 top-1/2 -translate-y-1/2 p-2 rounded-lg text-[#E2BC6B] hover:text-[#F8E7B9] hover:bg-[#122044] disabled:opacity-30 disabled:hover:bg-transparent transition-colors"
              aria-label="Abrir caderno"
            >
              {loading ? (
                <div className="w-4 h-4 border-2 border-[#E2BC6B] border-t-transparent rounded-full animate-spin" />
              ) : (
                <ArrowRight className="w-4 h-4" />
              )}
            </button>
          </div>

          {error && (
            <p className="text-center text-xs text-rose-300 font-serif italic pt-1 animate-fade-in">
              {error}
            </p>
          )}
        </form>

        {/* Detalhe estético discreto de rodapé */}
        <div className="mt-8 flex items-center gap-2 text-[11px] text-[#94A3B8]/60 font-mono tracking-widest">
          <span className="w-6 h-[1px] bg-[#E2BC6B]/25" />
          <KeyRound className="w-3 h-3 text-[#E2BC6B]/60" />
          <span className="w-6 h-[1px] bg-[#E2BC6B]/25" />
        </div>
      </main>
    </div>
  );
}
