'use client';

import React from 'react';
import { Entry, getTodayFortaleza } from '@/lib/diary-types';
import { History, Sparkles, X } from 'lucide-react';

interface TodayMemoriesBannerProps {
  entries: Entry[];
  currentEntryId?: string;
  onSelectEntry: (entry: Entry) => void;
}

export function TodayMemoriesBanner({
  entries,
  currentEntryId,
  onSelectEntry,
}: TodayMemoriesBannerProps) {
  const [dismissed, setDismissed] = React.useState(false);

  // Calcula a lembrança
  const memory = React.useMemo(() => {
    const today = getTodayFortaleza(); // YYYY-MM-DD
    const [tYear, tMonth, tDay] = today.split('-');

    for (const e of entries) {
      if (e.id === currentEntryId) continue;
      const [eYear, eMonth, eDay] = e.publish_date.split('-');

      // 1. Mesmo dia no ano passado
      if (eYear !== tYear && eMonth === tMonth && eDay === tDay) {
        const diffYears = parseInt(tYear, 10) - parseInt(eYear, 10);
        return {
          entry: e,
          label: `Há exatamente ${diffYears} ${diffYears === 1 ? 'ano' : 'anos'}`,
        };
      }

      // 2. Mesmo dia em mês anterior do mesmo ano
      if (eYear === tYear && eMonth !== tMonth && eDay === tDay) {
        const diffMonths = parseInt(tMonth, 10) - parseInt(eMonth, 10);
        if (diffMonths > 0) {
          return {
            entry: e,
            label: `Há ${diffMonths} ${diffMonths === 1 ? 'mês' : 'meses'}`,
          };
        }
      }
    }
    return null;
  }, [entries, currentEntryId]);

  if (!memory || dismissed) return null;

  return (
    <div className="relative mb-6 p-4 rounded-2xl bg-gradient-to-r from-[#122044] via-[#1B2A58] to-[#122044] border border-[#E2BC6B]/40 shadow-xl backdrop-blur-md animate-in slide-in-from-top duration-500">
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-center gap-2.5">
          <div className="p-2 rounded-xl bg-[#E2BC6B]/20 text-[#E2BC6B]">
            <History className="w-4 h-4" />
          </div>
          <div>
            <div className="flex items-center gap-1.5">
              <span className="font-mono text-[10px] tracking-wider uppercase text-[#E2BC6B] font-semibold">
                Lembrança do Caderno
              </span>
              <span className="text-[10px] font-mono text-[#94A3B8]">
                • {memory.label}
              </span>
            </div>
            <p className="font-serif text-sm text-[#F2ECE1] mt-0.5">
              &quot;{memory.entry.title || 'Uma página especial'}&quot; foi escrita neste mesmo dia.
            </p>
          </div>
        </div>

        <div className="flex items-center gap-2 flex-shrink-0">
          <button
            onClick={() => onSelectEntry(memory.entry)}
            className="inline-flex items-center gap-1 px-3 py-1.5 rounded-xl text-xs font-serif font-semibold text-[#0B1021] bg-gradient-to-r from-[#E2BC6B] to-[#F3D58C] hover:brightness-110 transition-all shadow-md"
          >
            <Sparkles className="w-3 h-3" />
            <span>Reviver</span>
          </button>
          <button
            onClick={() => setDismissed(true)}
            className="p-1.5 rounded-lg text-[#94A3B8] hover:text-[#F2ECE1] transition-colors"
            title="Dispensar lembrança"
          >
            <X className="w-4 h-4" />
          </button>
        </div>
      </div>
    </div>
  );
}

