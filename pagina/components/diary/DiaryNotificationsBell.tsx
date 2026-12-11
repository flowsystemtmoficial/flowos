'use client';

import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Bell, Check, CheckCheck, BookOpen, MessageSquare } from 'lucide-react';
import { DiaryRole, Entry, getTodayFortaleza } from '@/lib/diary-types';

interface DiaryNotificationsBellProps {
  entries: Entry[];
  viewerRole: DiaryRole;
  onRefresh?: () => void | Promise<void>;
  onSelectEntry?: (entryId: string) => void;
}

interface NotificationItem {
  id: string;
  kind: 'letter' | 'note';
  entryId: string;
  entryTitle: string;
  authorRole: DiaryRole;
  preview: string;
  createdAt: string;
}

export function DiaryNotificationsBell({
  entries,
  viewerRole,
  onRefresh,
  onSelectEntry,
}: DiaryNotificationsBellProps) {
  const [open, setOpen] = useState(false);
  const [markingId, setMarkingId] = useState<string | null>(null);
  const [markingAll, setMarkingAll] = useState(false);
  const containerRef = useRef<HTMLDivElement>(null);

  // Fecha o painel ao clicar fora
  useEffect(() => {
    if (!open) return;
    const handleClick = (e: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(e.target as Node)) {
        setOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClick);
    return () => document.removeEventListener('mousedown', handleClick);
  }, [open]);

  const notifications = useMemo<NotificationItem[]>(() => {
    const today = getTodayFortaleza();
    const list: NotificationItem[] = [];

    for (const entry of entries) {
      if (viewerRole === 'partner') {
        if (entry.status !== 'published' || entry.publish_date > today) continue;
      }

      const entryTitle = entry.title?.trim() || `Carta de ${entry.publish_date.split('-').reverse().slice(0, 2).join('/')}`;

      // 1. Carta não lida escrita pelo outro autor
      if (entry.author_role !== viewerRole && !entry.read_at) {
        const snippet = entry.content?.trim()
          ? entry.content.trim().slice(0, 90)
          : entry.audio_url
            ? '🎤 Mensagem em áudio'
            : '🎬 Novo vídeo anexado';
        list.push({
          id: `letter:${entry.id}`,
          kind: 'letter',
          entryId: entry.id,
          entryTitle,
          authorRole: entry.author_role,
          preview: snippet,
          createdAt: entry.created_at || entry.publish_date,
        });
      }

      // 2. Notas à margem não vistas pelo viewerRole
      for (const note of entry.notes || []) {
        if (note.author_role === viewerRole) continue;
        const seenBy = Array.isArray(note.seen_by) ? note.seen_by : [];
        if (seenBy.includes(viewerRole)) continue;

        const snippet = note.content?.trim()
          ? note.content.trim().slice(0, 90)
          : note.audio_url
            ? '🎤 Nota em áudio'
            : note.image_url
              ? '🖼️ Foto na margem'
              : 'Nova anotação à margem';

        list.push({
          id: `note:${entry.id}:${note.id}`,
          kind: 'note',
          entryId: entry.id,
          entryTitle,
          authorRole: note.author_role,
          preview: snippet,
          createdAt: note.created_at,
        });
      }
    }

    list.sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime());
    return list;
  }, [entries, viewerRole]);

  const markLetterRead = async (entryId: string) => {
    await fetch(`/api/diary/entries/${entryId}/interact`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({}),
    });
  };

  const markNotesSeen = async (entryId: string) => {
    await fetch(`/api/diary/entries/${entryId}/notes`, {
      method: 'PATCH',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ action: 'mark_seen' }),
    });
  };

  const handleMarkOne = async (item: NotificationItem, e?: React.MouseEvent) => {
    e?.stopPropagation();
    if (markingId || markingAll) return;
    setMarkingId(item.id);
    try {
      if (item.kind === 'letter') {
        await markLetterRead(item.entryId);
      } else {
        await markNotesSeen(item.entryId);
      }
      await onRefresh?.();
    } catch (err) {
      console.error('[DiaryNotificationsBell] Erro ao marcar como lida:', err);
    } finally {
      setMarkingId(null);
    }
  };

  const handleMarkAll = async () => {
    if (markingAll || notifications.length === 0) return;
    setMarkingAll(true);
    try {
      const letterEntryIds = Array.from(
        new Set(notifications.filter((n) => n.kind === 'letter').map((n) => n.entryId))
      );
      const noteEntryIds = Array.from(
        new Set(notifications.filter((n) => n.kind === 'note').map((n) => n.entryId))
      );

      await Promise.all([
        ...letterEntryIds.map((id) => markLetterRead(id)),
        ...noteEntryIds.map((id) => markNotesSeen(id)),
      ]);
      await onRefresh?.();
    } catch (err) {
      console.error('[DiaryNotificationsBell] Erro ao marcar todas:', err);
    } finally {
      setMarkingAll(false);
    }
  };

  const handleOpenItem = async (item: NotificationItem) => {
    await handleMarkOne(item);
    setOpen(false);
    if (onSelectEntry) {
      onSelectEntry(item.entryId);
    }
  };

  const formatTime = (iso: string) => {
    try {
      const d = new Date(iso);
      return d.toLocaleString('pt-BR', {
        day: '2-digit',
        month: '2-digit',
        hour: '2-digit',
        minute: '2-digit',
      });
    } catch {
      return '';
    }
  };

  const count = notifications.length;

  return (
    <div ref={containerRef} className="relative">
      <button
        type="button"
        onClick={() => setOpen((prev) => !prev)}
        title={count > 0 ? `${count} notificação(ões) não lida(s)` : 'Notificações'}
        className={`relative p-2 rounded-xl border transition-all ${
          count > 0
            ? 'border-[#E2BC6B]/45 bg-[#122044] text-[#E2BC6B] hover:bg-[#1A2E5E] shadow-[0_0_12px_rgba(226,188,107,0.18)]'
            : 'border-transparent text-[#94A3B8] hover:text-[#E2BC6B] hover:bg-[#122044]/60'
        }`}
      >
        <Bell className={`w-4 h-4 ${count > 0 ? 'animate-pulse' : ''}`} />
        {count > 0 && (
          <span className="absolute -top-1.5 -right-1.5 min-w-[18px] h-[18px] px-1 rounded-full bg-[#E2BC6B] text-[#050A18] text-[10px] font-mono font-bold flex items-center justify-center shadow-sm">
            {count > 9 ? '9+' : count}
          </span>
        )}
      </button>

      {open && (
        <div className="absolute right-0 mt-2 w-80 sm:w-96 rounded-2xl bg-[#0B142A]/98 backdrop-blur-xl border border-[#E2BC6B]/30 shadow-[0_20px_60px_rgba(0,0,0,0.75)] z-50 overflow-hidden">
          <div className="px-4 py-3 border-b border-[#1E2E52] flex items-center justify-between gap-2">
            <div className="flex items-center gap-2">
              <Bell className="w-4 h-4 text-[#E2BC6B]" />
              <span className="font-serif text-sm font-medium text-[#F2ECE1]">
                Notificações {count > 0 ? `(${count})` : ''}
              </span>
            </div>

            {count > 0 && (
              <button
                type="button"
                onClick={handleMarkAll}
                disabled={markingAll}
                className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-[#122044] hover:bg-[#1A2E5E] border border-[#E2BC6B]/30 text-[11px] font-serif text-[#E2BC6B] disabled:opacity-50 transition-colors"
              >
                <CheckCheck className="w-3.5 h-3.5" />
                <span>{markingAll ? 'Marcando...' : 'Marcar tudo como lida'}</span>
              </button>
            )}
          </div>

          <div className="max-h-80 overflow-y-auto divide-y divide-[#1E2E52]/60">
            {notifications.length === 0 ? (
              <div className="py-10 px-4 text-center space-y-1.5">
                <p className="text-sm font-serif italic text-[#E2BC6B]">✨ Tudo lido por aqui</p>
                <p className="text-xs text-[#94A3B8]">
                  Quando houver uma nova carta ou anotação à margem, você verá aqui.
                </p>
              </div>
            ) : (
              notifications.map((item) => {
                const isPartnerAuthor = item.authorRole === 'partner';
                const authorLabel = isPartnerAuthor ? '🌙 Lua' : '✨ Estrela';
                const isBusy = markingId === item.id;
                return (
                  <div
                    key={item.id}
                    onClick={() => handleOpenItem(item)}
                    className="p-3.5 hover:bg-[#122044]/65 cursor-pointer transition-colors flex items-start gap-3"
                  >
                    <div
                      className={`mt-0.5 p-2 rounded-xl border shrink-0 ${
                        item.kind === 'letter'
                          ? 'bg-[#A5C8FF]/15 border-[#A5C8FF]/30 text-[#A5C8FF]'
                          : 'bg-[#E2BC6B]/15 border-[#E2BC6B]/30 text-[#E2BC6B]'
                      }`}
                    >
                      {item.kind === 'letter' ? (
                        <BookOpen className="w-4 h-4" />
                      ) : (
                        <MessageSquare className="w-4 h-4" />
                      )}
                    </div>

                    <div className="flex-1 min-w-0 space-y-1">
                      <div className="flex items-center justify-between gap-2">
                        <span className="text-[11px] font-mono text-[#E2BC6B]/90">
                          {item.kind === 'letter' ? 'Nova carta' : 'Nova nota à margem'} · {authorLabel}
                        </span>
                        <span className="text-[10px] font-mono text-[#94A3B8]/80 shrink-0">
                          {formatTime(item.createdAt)}
                        </span>
                      </div>
                      <p className="text-xs font-serif font-medium text-[#F2ECE1] truncate">
                        {item.entryTitle}
                      </p>
                      <p className="text-xs text-[#94A3B8] line-clamp-2 leading-relaxed">
                        {item.preview}
                      </p>
                    </div>

                    <button
                      type="button"
                      onClick={(e) => handleMarkOne(item, e)}
                      disabled={isBusy || markingAll}
                      title="Marcar como lida"
                      className="p-1.5 rounded-lg bg-[#070D1E] border border-[#1E2E52] text-[#94A3B8] hover:text-emerald-400 hover:border-emerald-500/40 transition-colors shrink-0"
                    >
                      <Check className={`w-3.5 h-3.5 ${isBusy ? 'animate-spin' : ''}`} />
                    </button>
                  </div>
                );
              })
            )}
          </div>
        </div>
      )}
    </div>
  );
}
