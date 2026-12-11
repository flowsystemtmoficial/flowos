'use client';

import React from 'react';
import { BookOpen, Check, Heart, Image as ImageIcon, Printer } from 'lucide-react';
import { Entry } from '@/lib/diary-types';

interface DiaryIndexDrawerProps {
  isOpen: boolean;
  onClose: () => void;
  sortedEntries: Entry[];
  filteredEntries: Entry[];
  currentIndex: number;
  authorFilter: 'all' | 'owner' | 'partner';
  setAuthorFilter: (f: 'all' | 'owner' | 'partner') => void;
  mediaFilter: 'all' | 'audio' | 'photo' | 'liked';
  setMediaFilter: (f: 'all' | 'audio' | 'photo' | 'liked') => void;
  pageInteractions: Record<string, { liked: boolean; read: boolean; reaction?: string | null }>;
  onSelectPage: (originalIndex: number) => void;
  onOpenPrint: () => void;
  formatDateExtenso: (dateStr: string) => string;
}

export function DiaryIndexDrawer({
  isOpen,
  onClose,
  sortedEntries,
  filteredEntries,
  currentIndex,
  authorFilter,
  setAuthorFilter,
  mediaFilter,
  setMediaFilter,
  pageInteractions,
  onSelectPage,
  onOpenPrint,
  formatDateExtenso,
}: DiaryIndexDrawerProps) {
  if (!isOpen) return null;

  return (
    <div className="fixed inset-0 z-50 flex">
      <div
        onClick={onClose}
        className="fixed inset-0 bg-black/60 backdrop-blur-xs transition-opacity"
      />

      <aside className="relative z-10 w-80 max-w-[85vw] h-full shadow-2xl flex flex-col p-6 overflow-y-auto bg-[#0B142A]/95 text-[#F2ECE1] border-r border-[#E2BC6B]/25 backdrop-blur-xl">
        <div className="flex items-center justify-between mb-4 pb-3 border-b border-[#E2BC6B]/15">
          <div className="flex items-center gap-2">
            <BookOpen className="w-4 h-4 text-[#E2BC6B]" />
            <h3 className="font-serif text-lg font-medium text-[#F2ECE1]">Índice do Caderno</h3>
          </div>
          <button
            onClick={onClose}
            className="text-xs font-mono text-[#94A3B8] hover:text-[#F2ECE1] p-1"
          >
            ✕
          </button>
        </div>

        {/* Filtro Discreto de Autoria */}
        <div className="flex items-center gap-1.5 p-1 rounded-xl bg-[#070D1E] border border-[#1E2E52] mb-2.5">
          <button
            onClick={() => setAuthorFilter('all')}
            className={`flex-1 py-1 text-[11px] font-serif rounded-lg transition-all ${
              authorFilter === 'all'
                ? 'bg-[#122044] text-[#F2ECE1] border border-[#E2BC6B]/30'
                : 'text-[#94A3B8] hover:text-[#F2ECE1]'
            }`}
          >
            Todas ({sortedEntries.length})
          </button>
          <button
            onClick={() => setAuthorFilter('owner')}
            className={`flex-1 py-1 text-[11px] font-serif rounded-lg transition-all flex items-center justify-center gap-1 ${
              authorFilter === 'owner'
                ? 'bg-[#E2BC6B]/20 text-[#E2BC6B] border border-[#E2BC6B]/40'
                : 'text-[#94A3B8] hover:text-[#E2BC6B]'
            }`}
            title="Cartas da Estrela"
          >
            <span>✨</span>
            <span>({sortedEntries.filter((e) => e.author_role === 'owner').length})</span>
          </button>
          <button
            onClick={() => setAuthorFilter('partner')}
            className={`flex-1 py-1 text-[11px] font-serif rounded-lg transition-all flex items-center justify-center gap-1 ${
              authorFilter === 'partner'
                ? 'bg-[#A5C8FF]/20 text-[#A5C8FF] border border-[#A5C8FF]/40'
                : 'text-[#94A3B8] hover:text-[#A5C8FF]'
            }`}
            title="Cartas da Lua"
          >
            <span>🌙</span>
            <span>({sortedEntries.filter((e) => e.author_role === 'partner').length})</span>
          </button>
        </div>

        {/* Filtros de Mídia & Favoritos */}
        <div className="flex flex-wrap gap-1.5 mb-4">
          {([
            ['all', 'Tudo'],
            ['audio', '🎙️ Áudio'],
            ['photo', '📷 Foto'],
            ['liked', '❤️ Guardadas'],
          ] as const).map(([key, label]) => (
            <button
              key={key}
              type="button"
              onClick={() => setMediaFilter(key)}
              className={`px-2.5 py-1 rounded-full text-[10.5px] font-serif border transition-all ${
                mediaFilter === key
                  ? 'bg-[#E2BC6B]/15 text-[#E2BC6B] border-[#E2BC6B]/50'
                  : 'bg-[#070D1E]/70 text-[#94A3B8] border-[#1E2E52] hover:text-[#F2ECE1]'
              }`}
            >
              {label}
            </button>
          ))}
        </div>

        <p className="text-xs font-serif italic text-[#94A3B8] mb-3">
          {filteredEntries.length} {filteredEntries.length === 1 ? 'página' : 'páginas'}
        </p>

        <ul className="space-y-2 flex-1">
          {filteredEntries.map((entry) => {
            const originalIndex = sortedEntries.findIndex((e) => e.id === entry.id);
            const isSelected = originalIndex === currentIndex;
            const isLiked = pageInteractions[entry.id]?.liked;
            const isRead = pageInteractions[entry.id]?.read;
            const entryIsOwner = entry.author_role === 'owner';

            return (
              <li key={entry.id}>
                <button
                  onClick={() => {
                    onSelectPage(originalIndex);
                    onClose();
                  }}
                  className={`w-full text-left p-3 rounded-xl border transition-all flex items-start justify-between gap-2 ${
                    isSelected
                      ? entryIsOwner
                        ? 'border-[#E2BC6B] bg-[#E2BC6B]/15 text-[#F2ECE1] shadow-[0_0_15px_rgba(226,188,107,0.15)]'
                        : 'border-[#A5C8FF] bg-[#A5C8FF]/15 text-[#F2ECE1] shadow-[0_0_15px_rgba(165,200,255,0.15)]'
                      : 'border-transparent hover:bg-[#122044]/60 text-[#94A3B8] hover:text-[#F2ECE1]'
                  }`}
                >
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-1.5 text-[11px] font-mono tracking-wider">
                      <span className={entryIsOwner ? 'text-[#E2BC6B]' : 'text-[#A5C8FF]'}>
                        {entryIsOwner ? '✨' : '🌙'} PÁGINA {originalIndex + 1}
                      </span>
                    </div>
                    <div className="font-serif text-sm truncate font-medium mt-0.5 text-[#F2ECE1]">
                      {entry.title || 'Sem título'}
                    </div>
                    <div className="text-[11px] font-serif italic text-[#94A3B8] mt-0.5">
                      {formatDateExtenso(entry.publish_date)}
                    </div>
                  </div>

                  <div className="flex items-center gap-1.5 pt-1">
                    {entry.audio_url && (
                      <span title="Contém áudio" className="text-[11px]">
                        🎙️
                      </span>
                    )}
                    {(entry.image_url || (entry.image_urls && entry.image_urls.length > 0)) && (
                      <span title="Contém foto">
                        <ImageIcon className="w-3.5 h-3.5 text-[#E2BC6B]" />
                      </span>
                    )}
                    {isLiked && <Heart className="w-3.5 h-3.5 fill-[#E2BC6B] text-[#E2BC6B]" />}
                    {isRead && !isLiked && <Check className="w-3.5 h-3.5 text-emerald-400" />}
                  </div>
                </button>
              </li>
            );
          })}
        </ul>

        <div className="pt-4 mt-3 border-t border-[#E2BC6B]/20">
          <button
            onClick={() => {
              onClose();
              onOpenPrint();
            }}
            className="w-full py-2.5 px-3 rounded-xl bg-gradient-to-r from-[#122044] to-[#1A2E5E] border border-[#E2BC6B]/40 hover:border-[#E2BC6B]/70 text-[#F2ECE1] text-xs font-serif flex items-center justify-center gap-2 transition-all shadow-md group"
          >
            <Printer className="w-4 h-4 text-[#E2BC6B] group-hover:scale-110 transition-transform" />
            <span>Exportar Livro para Impressão</span>
          </button>
        </div>
      </aside>
    </div>
  );
}
