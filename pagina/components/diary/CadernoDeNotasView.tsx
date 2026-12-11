'use client';

import React, { useState, useEffect, useCallback, useRef } from 'react';
import { KeyGate } from '@/components/diary/KeyGate';
import { ReadingMode } from '@/components/diary/ReadingMode';
import { AuthorStudio } from '@/components/diary/AuthorStudio';
import { Entry, DiaryRole, getTodayFortaleza } from '@/lib/diary-types';
import { BookOpen } from 'lucide-react';

interface CadernoDeNotasViewProps {
  initialEntryId?: string;
}

export function CadernoDeNotasView({ initialEntryId }: CadernoDeNotasViewProps) {
  const [checkingAuth, setCheckingAuth] = useState(true);
  const [role, setRole] = useState<DiaryRole | null>(null);
  const [entries, setEntries] = useState<Entry[]>([]);
  const [, setLoadingEntries] = useState(false);
  const [authorPreview, setAuthorPreview] = useState(Boolean(initialEntryId));
  const [previewEntryId, setPreviewEntryId] = useState<string | undefined>(initialEntryId);
  const lastEntriesHashRef = useRef<string>('');
  const fetchingRef = useRef<boolean>(false);

  // Busca as entradas conforme a permissão do usuário (com diff silencioso para zero flicker)
  const fetchEntries = useCallback(async (silent = false) => {
    if (fetchingRef.current) return;
    fetchingRef.current = true;
    if (!silent) setLoadingEntries(true);
    try {
      const res = await fetch('/api/diary/entries', { cache: 'no-store' });
      if (res.ok) {
        const data = await res.json();
        const next: Entry[] = data.entries || [];
        const nextHash = JSON.stringify(next);
        if (nextHash !== lastEntriesHashRef.current) {
          lastEntriesHashRef.current = nextHash;
          setEntries(next);
        }
      } else if (res.status === 401) {
        setRole(null);
      }
    } catch (e) {
      console.warn('[Diário] Erro ao buscar entradas:', e);
    } finally {
      fetchingRef.current = false;
      if (!silent) setLoadingEntries(false);
    }
  }, []);

  // Verifica se já existe sessão válida ao abrir
  useEffect(() => {
    async function checkCurrentSession() {
      try {
        const res = await fetch('/api/diary/auth');
        const data = await res.json();
        if (data.authenticated && data.role) {
          const rawRole = data.role;
          const normalized: DiaryRole =
            rawRole === 'partner' || rawRole === 'reader' ? 'partner' : 'owner';
          setRole(normalized);
        } else {
          setRole(null);
        }
      } catch {
        setRole(null);
      } finally {
        setCheckingAuth(false);
      }
    }
    checkCurrentSession();
  }, []);

  // Ao obter papel autenticado, carrega e mantém sincronizado em tempo real
  useEffect(() => {
    if (!role) return;
    fetchEntries(false);

    const interval = setInterval(() => {
      if (document.visibilityState === 'visible') {
        fetchEntries(true);
      }
    }, 5000);

    const handleWake = () => {
      if (document.visibilityState === 'visible') {
        fetchEntries(true);
      }
    };

    window.addEventListener('focus', handleWake);
    window.addEventListener('online', handleWake);
    document.addEventListener('visibilitychange', handleWake);

    return () => {
      clearInterval(interval);
      window.removeEventListener('focus', handleWake);
      window.removeEventListener('online', handleWake);
      document.removeEventListener('visibilitychange', handleWake);
    };
  }, [role, fetchEntries]);

  // Atualiza o título da aba com a contagem de novidades não lidas
  useEffect(() => {
    if (!role) {
      document.title = 'Caderno de Notas';
      return;
    }
    const today = getTodayFortaleza();
    let unread = 0;
    for (const entry of entries) {
      if (role === 'partner' && (entry.status !== 'published' || entry.publish_date > today)) {
        continue;
      }
      if (entry.author_role !== role && !entry.read_at) unread++;
      for (const note of entry.notes || []) {
        if (note.author_role !== role && !(note.seen_by || []).includes(role)) {
          unread++;
        }
      }
    }
    document.title = unread > 0 ? `(${unread}) Caderno de Notas` : 'Caderno de Notas';
  }, [entries, role]);

  const handleLock = () => {
    setRole(null);
    setEntries([]);
    setAuthorPreview(false);
  };

  const handleAuthSuccess = (newRole: DiaryRole | 'author' | 'reader') => {
    const normalized: DiaryRole =
      newRole === 'partner' || newRole === 'reader' ? 'partner' : 'owner';
    setRole(normalized);
  };

  const handleOpenPreview = (entryId?: string) => {
    setPreviewEntryId(entryId);
    setAuthorPreview(true);
    if (entryId && typeof window !== 'undefined') {
      window.history.replaceState(null, '', `/cadernodenotas/${entryId}`);
    }
  };

  const handleExitPreview = () => {
    setAuthorPreview(false);
    setPreviewEntryId(undefined);
    if (typeof window !== 'undefined') {
      window.history.replaceState(null, '', '/cadernodenotas');
    }
  };

  if (checkingAuth) {
    return (
      <div className="min-h-screen w-full flex items-center justify-center bg-[#050A18] text-[#94A3B8]">
        <div className="flex flex-col items-center gap-3">
          <BookOpen className="w-6 h-6 animate-pulse text-[#E2BC6B]" />
          <span className="font-serif italic text-xs tracking-wider text-[#94A3B8]">
            Abrindo páginas...
          </span>
        </div>
      </div>
    );
  }

  if (!role) {
    return <KeyGate onSuccess={handleAuthSuccess} />;
  }

  if (role === 'owner' && !authorPreview) {
    return (
      <AuthorStudio
        entries={entries}
        onRefresh={fetchEntries}
        onLock={handleLock}
        onPreview={handleOpenPreview}
      />
    );
  }

  return (
    <ReadingMode
      entries={entries}
      userRole={role}
      initialEntryId={previewEntryId}
      onLock={handleLock}
      onRefresh={fetchEntries}
      isAuthorPreview={authorPreview}
      onExitPreview={handleExitPreview}
    />
  );
}
