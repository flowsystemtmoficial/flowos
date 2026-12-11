'use client';

import React, { useState } from 'react';
import { Entry } from '@/lib/diary-types';
import { Printer, X, BookOpen, Check } from 'lucide-react';

interface BookPrintModalProps {
  entries: Entry[];
  isOpen: boolean;
  onClose: () => void;
}

export function BookPrintModal({ entries, isOpen, onClose }: BookPrintModalProps) {
  const [includePhotos, setIncludePhotos] = useState(true);
  const [includeNotes, setIncludeNotes] = useState(true);

  if (!isOpen) return null;

  const sortedEntries = [...entries].sort((a, b) =>
    a.publish_date.localeCompare(b.publish_date)
  );

  const handlePrint = () => {
    window.print();
  };

  return (
    <div className="fixed inset-0 z-50 overflow-y-auto bg-black/90 backdrop-blur-xl flex justify-center p-0 sm:p-4 print:p-0 print:bg-white print:static">
      {/* Barra de Ações Superior (Oculta na Impressão) */}
      <div className="fixed top-4 inset-x-4 max-w-3xl mx-auto flex items-center justify-between z-50 p-4 rounded-2xl bg-[#0B142A]/90 border border-[#E2BC6B]/30 shadow-2xl backdrop-blur-md print:hidden">
        <div className="flex items-center gap-2">
          <BookOpen className="w-5 h-5 text-[#E2BC6B]" />
          <div>
            <h2 className="font-serif text-sm sm:text-base text-[#F2ECE1] font-semibold">
              Diagramação para Livro Físico
            </h2>
            <p className="font-mono text-[10px] text-[#94A3B8]">
              {sortedEntries.length} páginas prontas para impressão
            </p>
          </div>
        </div>

        <div className="flex items-center gap-2">
          {/* Opções de Impressão */}
          <button
            onClick={() => setIncludePhotos((p) => !p)}
            className={`hidden sm:inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-serif border transition-all ${
              includePhotos
                ? 'bg-[#E2BC6B]/20 text-[#E2BC6B] border-[#E2BC6B]/40'
                : 'text-[#94A3B8] border-transparent hover:bg-white/5'
            }`}
          >
            <Check className={`w-3 h-3 ${includePhotos ? 'opacity-100' : 'opacity-0'}`} />
            <span>Fotos</span>
          </button>

          <button
            onClick={() => setIncludeNotes((p) => !p)}
            className={`hidden sm:inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-xs font-serif border transition-all ${
              includeNotes
                ? 'bg-[#E2BC6B]/20 text-[#E2BC6B] border-[#E2BC6B]/40'
                : 'text-[#94A3B8] border-transparent hover:bg-white/5'
            }`}
          >
            <Check className={`w-3 h-3 ${includeNotes ? 'opacity-100' : 'opacity-0'}`} />
            <span>Anotações</span>
          </button>

          <button
            onClick={handlePrint}
            className="inline-flex items-center gap-2 px-4 py-2 rounded-xl text-xs font-serif font-bold text-[#0B1021] bg-gradient-to-r from-[#E2BC6B] to-[#F3D58C] hover:brightness-110 shadow-lg transition-all"
          >
            <Printer className="w-4 h-4" />
            <span>Imprimir / PDF</span>
          </button>

          <button
            onClick={onClose}
            className="p-2 rounded-xl text-[#94A3B8] hover:text-rose-400 hover:bg-[#122044] transition-all ml-1"
            title="Fechar"
          >
            <X className="w-5 h-5" />
          </button>
        </div>
      </div>

      {/* Conteúdo do Livro para Impressão */}
      <div className="w-full max-w-3xl my-20 sm:my-24 bg-white text-black p-8 sm:p-14 rounded-2xl shadow-2xl print:my-0 print:p-0 print:shadow-none print:w-full print:max-w-none">
        {/* Estilos Especiais de Impressão */}
        <style jsx global>{`
          @media print {
            body {
              background: white !important;
              color: black !important;
            }
            .page-break {
              page-break-after: always;
              break-after: page;
            }
            @page {
              size: A5;
              margin: 20mm 15mm 20mm 15mm;
            }
          }
        `}</style>

        {/* 1. Capa do Livro */}
        <div className="page-break min-h-[70vh] flex flex-col items-center justify-center text-center p-8 border-4 border-double border-neutral-300">
          <div className="text-3xl mb-4 text-amber-700">✨ • 🌙</div>
          <h1 className="font-serif text-3xl sm:text-4xl font-normal tracking-wide text-neutral-900 uppercase mb-3">
            O Nosso Livro
          </h1>
          <p className="font-serif italic text-base text-neutral-600 mb-8">
            Páginas do nosso diário compartilhado
          </p>
          <div className="w-16 h-px bg-amber-700/40 my-4" />
          <p className="font-mono text-xs uppercase tracking-widest text-neutral-500 mt-6">
            Edição Especial para Guardar
          </p>
        </div>

        {/* 2. Folha de Rosto / Dedicatória */}
        <div className="page-break min-h-[70vh] flex flex-col items-center justify-center text-center p-8">
          <p className="font-serif italic text-lg sm:text-xl text-neutral-700 max-w-md leading-relaxed">
            &ldquo;Para cada amanhecer e cada anoitecer que construímos juntos.
            Guardamos aqui o que o tempo não pode apagar.&rdquo;
          </p>
        </div>

        {/* 3. Sumário */}
        <div className="page-break p-8">
          <h2 className="font-serif text-2xl font-normal text-neutral-900 border-b border-neutral-300 pb-3 mb-6 uppercase tracking-wider text-center">
            Sumário
          </h2>
          <div className="space-y-3 font-serif">
            {sortedEntries.map((e, idx) => {
              const dateLabel = new Date(e.publish_date + 'T00:00:00').toLocaleDateString(
                'pt-BR',
                { day: '2-digit', month: 'long', year: 'numeric' }
              );
              return (
                <div key={e.id} className="flex items-baseline justify-between border-b border-dotted border-neutral-300 pb-1">
                  <div className="flex items-center gap-2">
                    <span className="text-xs">{e.author_role === 'owner' ? '✨' : '🌙'}</span>
                    <span className="text-sm font-medium text-neutral-800">
                      {e.title || `Página ${idx + 1}`}
                    </span>
                  </div>
                  <span className="font-mono text-xs text-neutral-500">
                    {dateLabel}
                  </span>
                </div>
              );
            })}
          </div>
        </div>

        {/* 4. As Páginas das Cartas */}
        {sortedEntries.map((entry, idx) => {
          const isOwner = entry.author_role === 'owner';
          const dateLabel = new Date(entry.publish_date + 'T00:00:00').toLocaleDateString(
            'pt-BR',
            { weekday: 'long', day: '2-digit', month: 'long', year: 'numeric' }
          );

          return (
            <div key={entry.id} className="page-break p-6 sm:p-8 flex flex-col justify-between min-h-[85vh]">
              <div>
                {/* Cabeçalho da Carta */}
                <div className="border-b border-neutral-200 pb-4 mb-6 flex items-baseline justify-between">
                  <div>
                    <span className="font-mono text-[11px] tracking-wider uppercase text-neutral-500">
                      {isOwner ? '✨ Pela Estrela' : '🌙 Pela Lua'}
                    </span>
                    <h3 className="font-serif text-2xl font-normal text-neutral-900 mt-1">
                      {entry.title || `Página ${idx + 1}`}
                    </h3>
                  </div>
                  <span className="font-mono text-xs text-neutral-500 capitalize">
                    {dateLabel}
                  </span>
                </div>

                {/* Fotografia (se houver e selecionado) */}
                {includePhotos && entry.image_url && (
                  <div className="mb-6 flex justify-center">
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img
                      src={entry.image_url}
                      alt={entry.title || 'Foto'}
                      className="max-h-64 object-contain rounded border border-neutral-300 p-1 bg-neutral-50 shadow-sm"
                    />
                  </div>
                )}

                {/* Corpo do Texto */}
                <div className="font-serif text-base text-neutral-800 leading-[1.85] whitespace-pre-wrap text-justify">
                  {entry.content}
                </div>

                {/* Anotações à Margem (se houver e selecionado) */}
                {includeNotes && entry.notes && entry.notes.length > 0 && (
                  <div className="mt-8 pt-4 border-t border-dashed border-neutral-300">
                    <p className="font-mono text-[10px] uppercase tracking-wider text-neutral-500 mb-2">
                      Notas à Margem:
                    </p>
                    <div className="space-y-2">
                      {entry.notes.map((note) => (
                        <div key={note.id} className="text-xs font-serif italic text-neutral-600 pl-3 border-l-2 border-amber-600/40">
                          <span className="font-semibold not-italic">
                            {note.author_role === 'owner' ? '✨ Estrela: ' : '🌙 Lua: '}
                          </span>
                          {note.content}
                        </div>
                      ))}
                    </div>
                  </div>
                )}
              </div>

              {/* Rodapé com Número de Página */}
              <div className="text-center font-serif text-xs text-neutral-400 pt-8">
                - {idx + 1} -
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
}

