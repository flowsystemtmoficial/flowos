'use client';

import React, { useState, useEffect, useRef } from 'react';
import {
  Volume2,
  VolumeX,
  List,
  Heart,
  ChevronLeft,
  ChevronRight,
  BookOpen,
  Feather,
  Check,
  Image as ImageIcon,
  X,
  Maximize2,
  Sparkles,
  Edit3,
  Trash2,
  Plus,
  Upload,
  Link as LinkIcon,
  Moon,
  SunMedium,
  Printer,
  ShieldAlert,
  Flame,
} from 'lucide-react';
import { Entry, DiaryRole, getTodayFortaleza, DIARY_MOODS, DIARY_REACTIONS } from '@/lib/diary-types';
import { ambientAudio } from './AmbientMusic';
import { DiaryNotificationsBell } from './DiaryNotificationsBell';
import { CamouflageLock } from './CamouflageLock';
import { StarrySkyBackground } from './StarrySkyBackground';
import { WaxSealOverlay } from './WaxSealOverlay';
import { PhotoLightbox } from './PhotoLightbox';
import { MarginaliaNotes } from './MarginaliaNotes';
import { DiaryAudioPlayer, DiaryAudioRecorder } from './DiaryAudioControls';
import {
  DiaryMultiPhotoUploader,
  DiaryVideoLinksInput,
  DiaryVideoLinksViewer,
} from './DiaryMediaControls';
import { DiaryIndexDrawer } from './DiaryIndexDrawer';
import { TodayMemoriesBanner } from './TodayMemoriesBanner';
import { BookPrintModal } from './BookPrintModal';
import { playPageTurnSound } from './DiarySoundEffects';

interface ReadingModeProps {
  entries: Entry[];
  userRole?: DiaryRole;
  initialEntryId?: string;
  onLock: () => void;
  onRefresh?: () => Promise<void>;
  isAuthorPreview?: boolean;
  onExitPreview?: () => void;
}

export function ReadingMode({
  entries,
  userRole = 'partner',
  initialEntryId,
  onLock,
  onRefresh,
  isAuthorPreview = false,
  onExitPreview,
}: ReadingModeProps) {
  // Capa aberta ou fechada (ao iniciar, exibe capa fechada se não for preview nem link direto)
  const [coverOpened, setCoverOpened] = useState(isAuthorPreview || Boolean(initialEntryId));

  // Páginas disponíveis (ordenadas por data cronológica crescente)
  const sortedEntries = [...entries].sort((a, b) => {
    const d = a.publish_date.localeCompare(b.publish_date);
    if (d !== 0) return d;
    return a.created_at.localeCompare(b.created_at);
  });

  // Começa direto na página mais recente disponível
  const [currentIndex, setCurrentIndex] = useState(
    sortedEntries.length > 0 ? sortedEntries.length - 1 : 0
  );

  // Áudio ambiente
  const [isPlayingAudio, setIsPlayingAudio] = useState(false);

  // Drawer do Índice Lateral
  const [indexOpen, setIndexOpen] = useState(false);
  const [authorFilter, setAuthorFilter] = useState<'all' | 'owner' | 'partner'>('all');
  const [mediaFilter, setMediaFilter] = useState<'all' | 'audio' | 'photo' | 'liked'>('all');

  // Modal de Escrita/Edição para a Parceira
  const [writeModalOpen, setWriteModalOpen] = useState(false);
  const [editingEntryId, setEditingEntryId] = useState<string | null>(null);
  const [formTitle, setFormTitle] = useState('');
  const [formContent, setFormContent] = useState('');
  const [formImageUrls, setFormImageUrls] = useState<string[]>([]);
  const [formVideoLinks, setFormVideoLinks] = useState<string[]>([]);
  const [formAudioUrl, setFormAudioUrl] = useState('');
  const [formMood, setFormMood] = useState('');
  const [formUrlInput, setFormUrlInput] = useState('');
  const [uploadingImage, setUploadingImage] = useState(false);
  const [savingPost, setSavingPost] = useState(false);
  const [deletingId, setDeletingId] = useState<string | null>(null);

  // Lightbox da Foto em tela cheia
  const [selectedPhoto, setSelectedPhoto] = useState<string | null>(null);

  // Selo de cera virtual (rastreia páginas abertas na sessão)
  const [unsealedPages, setUnsealedPages] = useState<Record<string, boolean>>({});

  // Modal de Impressão do Livro Físico
  const [printModalOpen, setPrintModalOpen] = useState(false);

  // Ativação do som tátil de folhear papel
  const [tactileSound, setTactileSound] = useState(true);

  // Estado local das interações de cada página
  const [pageInteractions, setPageInteractions] = useState<
    Record<string, { liked: boolean; read: boolean; reaction?: string | null }>
  >({});

  // Animação de virada de página
  const [pageTransition, setPageTransition] = useState<'idle' | 'next' | 'prev'>('idle');

  // Gestos de Touch / Swipe
  const touchStartX = useRef<number | null>(null);
  const touchStartY = useRef<number | null>(null);
  const appliedInitialEntryRef = useRef<string | null>(null);

  const currentEntry = sortedEntries[currentIndex] || null;

  // Seleciona a carta da rota (/cadernodenotas/[id]) assim que as cartas carregarem
  useEffect(() => {
    if (!initialEntryId || sortedEntries.length === 0) return;
    if (appliedInitialEntryRef.current === initialEntryId) return;
    const idx = sortedEntries.findIndex((e) => e.id === initialEntryId);
    if (idx !== -1) {
      appliedInitialEntryRef.current = initialEntryId;
      setCurrentIndex(idx);
      setCoverOpened(true);
    }
  }, [initialEntryId, sortedEntries]);

  // Mantém a URL sincronizada com a carta aberta (/cadernodenotas/[id])
  useEffect(() => {
    if (!coverOpened || !currentEntry) return;
    const targetPath = `/cadernodenotas/${encodeURIComponent(currentEntry.id)}`;
    if (typeof window !== 'undefined' && window.location.pathname !== targetPath) {
      window.history.replaceState(null, '', targetPath);
    }
  }, [coverOpened, currentEntry]);

  // Atualiza mapa de interações e inicializa selo de cera
  useEffect(() => {
    const map: Record<string, { liked: boolean; read: boolean; reaction?: string | null }> = {};
    const unsealedMap: Record<string, boolean> = {};

    sortedEntries.forEach((e) => {
      const isRead = !!e.read_at;
      map[e.id] = { liked: e.liked, read: isRead, reaction: e.reaction || null };
      // Se já foi lida no passado, ou é do próprio autor, inicia deslacrada. Se for nova e do outro, vem selada com cera!
      if (isRead || e.author_role === userRole) {
        unsealedMap[e.id] = true;
      }
    });

    setPageInteractions(map);
    setUnsealedPages((prev) => ({ ...unsealedMap, ...prev }));
  }, [entries, userRole]);

  // Marca automaticamente a página atual como lida no servidor (apenas após quebrar o lacre)
  useEffect(() => {
    if (!currentEntry || isAuthorPreview) return;

    // Apenas marca como lida se a carta foi escrita pelo outro e já foi deslacrada
    const isOtherAuthor = currentEntry.author_role !== userRole;
    if (!isOtherAuthor || !unsealedPages[currentEntry.id]) return;

    const alreadyRead = pageInteractions[currentEntry.id]?.read;
    if (!alreadyRead) {
      setPageInteractions((prev) => ({
        ...prev,
        [currentEntry.id]: {
          ...prev[currentEntry.id],
          read: true,
        },
      }));

      // Notifica o backend silenciosamente
      fetch(`/api/diary/entries/${currentEntry.id}/interact`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({}),
      }).catch(() => { });
    }
  }, [currentIndex, currentEntry?.id, currentEntry?.author_role, userRole, isAuthorPreview, unsealedPages]);

  // Alterna o áudio ambiente
  const toggleAudio = () => {
    if (!ambientAudio) return;
    const active = ambientAudio.toggle();
    setIsPlayingAudio(active);
  };

  useEffect(() => {
    return () => {
      try {
        ambientAudio?.stop();
      } catch { }
    };
  }, []);

  // Interação do Coração
  const handleLike = async () => {
    if (!currentEntry) return;

    // Regra: cada pessoa só pode curtir cartas escritas pela outra
    if (currentEntry.author_role === userRole) return;

    const currentLiked = pageInteractions[currentEntry.id]?.liked || false;
    const newLiked = !currentLiked;

    setPageInteractions((prev) => ({
      ...prev,
      [currentEntry.id]: {
        ...prev[currentEntry.id],
        liked: newLiked,
        read: true,
      },
    }));

    try {
      await fetch(`/api/diary/entries/${currentEntry.id}/interact`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ liked: newLiked }),
      });
      if (onRefresh) onRefresh();
    } catch (e) {
      console.warn('Erro ao curtir página:', e);
    }
  };

  const handleReaction = async (emoji: string) => {
    if (!currentEntry || isAuthorPreview) return;
    if (currentEntry.author_role === userRole) return;

    const currentReaction = pageInteractions[currentEntry.id]?.reaction;
    const nextReaction = currentReaction === emoji ? null : emoji;

    setPageInteractions((prev) => ({
      ...prev,
      [currentEntry.id]: {
        ...prev[currentEntry.id],
        reaction: nextReaction,
        read: true,
      },
    }));

    try {
      await fetch(`/api/diary/entries/${currentEntry.id}/interact`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ reaction: nextReaction }),
      });
    } catch (e) {
      console.warn('Erro ao registrar reação:', e);
    }
  };

  // Navegação entre páginas com som tátil e transição 3D
  const goToNextPage = () => {
    if (currentIndex < sortedEntries.length - 1) {
      if (tactileSound) playPageTurnSound();
      setPageTransition('next');
      setTimeout(() => {
        setCurrentIndex((i) => i + 1);
        setPageTransition('idle');
      }, 200);
    }
  };

  const goToPrevPage = () => {
    if (currentIndex > 0) {
      if (tactileSound) playPageTurnSound();
      setPageTransition('prev');
      setTimeout(() => {
        setCurrentIndex((i) => i - 1);
        setPageTransition('idle');
      }, 200);
    }
  };

  // Formatação de confirmação de leitura com horário poético
  const formatReadReceipt = (isoString?: string | null) => {
    if (!isoString) return null;
    try {
      const d = new Date(isoString);
      const todayStr = getTodayFortaleza();
      const dStr = d.toISOString().slice(0, 10);
      const timeStr = d.toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' });
      if (dStr === todayStr) {
        return `Lida hoje às ${timeStr} sob o luar`;
      }
      const dayMonth = d.toLocaleDateString('pt-BR', { day: '2-digit', month: '2-digit' });
      return `Lida em ${dayMonth} às ${timeStr} sob o luar`;
    } catch {
      return 'Lida sob o luar';
    }
  };

  // Gestos de Swipe no Mobile
  const handleTouchStart = (e: React.TouchEvent) => {
    touchStartX.current = e.touches[0].clientX;
    touchStartY.current = e.touches[0].clientY;
  };

  const handleTouchEnd = (e: React.TouchEvent) => {
    if (touchStartX.current === null || touchStartY.current === null) return;
    const diffX = touchStartX.current - e.changedTouches[0].clientX;
    const diffY = touchStartY.current - e.changedTouches[0].clientY;

    if (Math.abs(diffX) > Math.abs(diffY) && Math.abs(diffX) > 45) {
      if (diffX > 0) {
        goToNextPage();
      } else {
        goToPrevPage();
      }
    }
    touchStartX.current = null;
    touchStartY.current = null;
  };

  // Formatação de data em português
  const formatDateExtenso = (dateStr: string) => {
    try {
      const [year, month, day] = dateStr.split('-').map(Number);
      const date = new Date(year, month - 1, day);
      return new Intl.DateTimeFormat('pt-BR', {
        weekday: 'long',
        day: 'numeric',
        month: 'long',
        year: 'numeric',
      }).format(date);
    } catch {
      return dateStr;
    }
  };

  // ── Handlers de Escrita para a Parceira ────────────────────────────────────
  const openWriteModal = (entryToEdit?: Entry) => {
    if (entryToEdit) {
      setEditingEntryId(entryToEdit.id);
      setFormTitle(entryToEdit.title || '');
      setFormContent(entryToEdit.content || '');
      setFormImageUrls(
        entryToEdit.image_urls && entryToEdit.image_urls.length > 0
          ? entryToEdit.image_urls
          : entryToEdit.image_url
            ? [entryToEdit.image_url]
            : []
      );
      setFormVideoLinks(entryToEdit.video_links || []);
      setFormAudioUrl(entryToEdit.audio_url || '');
      setFormMood(entryToEdit.mood || '');
    } else {
      setEditingEntryId(null);
      setFormTitle('');
      setFormContent('');
      setFormImageUrls([]);
      setFormVideoLinks([]);
      setFormAudioUrl('');
      setFormMood('');
    }
    setFormUrlInput('');
    setWriteModalOpen(true);
  };

  const closeWriteModal = () => {
    setWriteModalOpen(false);
    setEditingEntryId(null);
    setFormTitle('');
    setFormContent('');
    setFormImageUrls([]);
    setFormVideoLinks([]);
    setFormAudioUrl('');
    setFormMood('');
  };

  const handleImageUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;

    setUploadingImage(true);
    try {
      const formData = new FormData();
      formData.append('file', file);

      const res = await fetch('/api/upload', {
        method: 'POST',
        body: formData,
      });

      if (res.ok) {
        const data = await res.json();
        if (data.url) {
          setFormImageUrls((prev) => [...prev, data.url]);
          return;
        }
      }

      // Fallback local via canvas compact
      const reader = new FileReader();
      reader.onload = (event) => {
        const img = new Image();
        img.onload = () => {
          const canvas = document.createElement('canvas');
          const MAX_WIDTH = 1200;
          const scale = Math.min(1, MAX_WIDTH / img.width);
          canvas.width = Math.round(img.width * scale);
          canvas.height = Math.round(img.height * scale);
          const ctx = canvas.getContext('2d');
          if (ctx) {
            ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
            const compressed = canvas.toDataURL('image/jpeg', 0.85);
            setFormImageUrls((prev) => [...prev, compressed]);
          }
        };
        img.src = event.target?.result as string;
      };
      reader.readAsDataURL(file);
    } catch (err) {
      console.error('Erro no upload da foto:', err);
      alert('Não foi possível carregar a foto. Tente novamente.');
    } finally {
      setUploadingImage(false);
      e.target.value = '';
    }
  };

  const handleSavePartnerEntry = async (status: 'published' | 'draft') => {
    if ((!formContent.trim() && !formAudioUrl.trim() && formVideoLinks.length === 0) || savingPost) return;

    setSavingPost(true);
    try {
      if (editingEntryId) {
        const res = await fetch(`/api/diary/entries/${editingEntryId}`, {
          method: 'PUT',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            title: formTitle.trim() || null,
            content: formContent.trim(),
            image_url: formImageUrls[0] || null,
            image_urls: formImageUrls,
            video_links: formVideoLinks,
            audio_url: formAudioUrl.trim() || null,
            mood: formMood || null,
            status,
          }),
        });
        if (!res.ok) {
          const errData = await res.json().catch(() => ({}));
          throw new Error(errData.error || 'Falha ao atualizar carta');
        }
      } else {
        const res = await fetch('/api/diary/entries', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            title: formTitle.trim() || null,
            content: formContent.trim(),
            image_url: formImageUrls[0] || null,
            image_urls: formImageUrls,
            video_links: formVideoLinks,
            audio_url: formAudioUrl.trim() || null,
            mood: formMood || null,
            status,
          }),
        });
        if (!res.ok) {
          const errData = await res.json().catch(() => ({}));
          throw new Error(errData.error || 'Falha ao guardar carta');
        }
      }

      if (onRefresh) {
        await onRefresh();
      }
      closeWriteModal();
    } catch (err) {
      alert(err instanceof Error ? err.message : 'Erro ao guardar carta.');
    } finally {
      setSavingPost(false);
    }
  };

  const handleDeletePartnerEntry = async (id: string) => {
    if (!confirm('Deseja realmente apagar esta carta do diário?')) return;
    setDeletingId(id);
    try {
      const res = await fetch(`/api/diary/entries/${id}`, { method: 'DELETE' });
      if (!res.ok) throw new Error('Falha ao excluir carta');
      if (onRefresh) await onRefresh();
      if (currentIndex > 0) setCurrentIndex((i) => i - 1);
    } catch (err) {
      alert('Não foi possível excluir a carta.');
      console.error(err);
    } finally {
      setDeletingId(null);
    }
  };

  // Filtro do Índice Lateral
  const filteredEntries = sortedEntries.filter((e) => {
    if (authorFilter !== 'all' && e.author_role !== authorFilter) return false;
    if (mediaFilter === 'audio' && !e.audio_url) return false;
    if (mediaFilter === 'photo' && !e.image_url) return false;
    if (mediaFilter === 'liked' && !pageInteractions[e.id]?.liked) return false;
    return true;
  });

  // ── Capa de Abertura do Caderno (Inspirada na Noite Estrelada) ───────────────
  if (!coverOpened) {
    return (
      <div className="min-h-screen w-full flex items-center justify-center p-6 bg-[#050A18] relative overflow-hidden select-none">
        <StarrySkyBackground />
        <CamouflageLock onLock={onLock} />

        <div
          onClick={() => setCoverOpened(true)}
          className="cursor-pointer max-w-sm w-full aspect-[1/1.42] bg-[#0A1326] rounded-2xl shadow-[0_25px_60px_rgba(0,0,0,0.85)] p-8 flex flex-col justify-between items-center text-[#F2ECE1] relative border-4 border-[#070E1C] transition-transform duration-300 hover:scale-[1.01] active:scale-[0.99] group overflow-hidden z-10"
        >
          {/* Costura lateral clássica em fio dourado sutil */}
          <div className="absolute left-4 top-0 bottom-0 w-[2px] border-r-2 border-dashed border-[#E2BC6B]/30" />

          {/* Lombada com gradiente de profundidade noturna */}
          <div className="absolute left-0 top-0 bottom-0 w-8 bg-gradient-to-r from-black/70 to-transparent pointer-events-none" />

          {/* Brilho celestial e filigrana no canto superior */}
          <div className="w-full flex justify-between items-center text-[#E2BC6B] opacity-80 pl-4">
            <span className="text-xs tracking-widest font-mono text-[#A5C8FF]/80 flex items-center gap-1">
              <span>✨</span>
              <span className="text-[10px] opacity-60">·</span>
              <span>🌙</span>
            </span>
            <Feather className="w-4 h-4 text-[#E2BC6B]" />
          </div>

          {/* Plaqueta central dourada */}
          <div className="border border-[#E2BC6B]/40 p-6 rounded-xl text-center bg-[#070D1E]/80 backdrop-blur-md w-full max-w-[240px] shadow-[0_8px_30px_rgba(0,0,0,0.6)]">
            <div className="w-8 h-[1px] bg-[#E2BC6B] mx-auto mb-3 opacity-60" />
            <h1 className="font-serif text-2xl tracking-widest uppercase font-light text-[#F2ECE1] mb-1">
              Caderno
            </h1>
            <p className="font-serif italic text-sm text-[#E2BC6B]">
              Páginas de cada dia
            </p>
            <div className="w-8 h-[1px] bg-[#E2BC6B] mx-auto mt-3 opacity-60" />
          </div>

          {/* Dica de toque */}
          <div className="text-center">
            <p className="text-[11px] font-mono tracking-widest uppercase text-[#E2BC6B]/75 group-hover:text-[#F8E7B9] transition-colors">
              Toque para abrir
            </p>
            <div className="w-1.5 h-1.5 rounded-full bg-[#E2BC6B] mx-auto mt-2 animate-ping shadow-[0_0_8px_#E2BC6B]" />
          </div>
        </div>
      </div>
    );
  }

  // Identificação poética do autor da carta ativa
  const isOwnerEntry = currentEntry?.author_role === 'owner';
  const isOwnEntry = currentEntry?.author_role === userRole;

  // ── Layout Principal do Modo Leitura (Noite Estrelada) ────────────────────
  return (
    <div
      onTouchStart={handleTouchStart}
      onTouchEnd={handleTouchEnd}
      className="min-h-screen w-full flex flex-col justify-between relative select-text bg-[#050A18] text-[#F2ECE1] overflow-x-hidden"
    >
      {/* Céu Estrelado Animado */}
      <StarrySkyBackground />

      {/* Botão de Camuflagem Rápida Fixo */}
      <CamouflageLock onLock={onLock} />

      {/* Header Fixo com Controles Discretos */}
      <header className="w-full max-w-xl mx-auto px-4 sm:px-5 py-4 flex items-center justify-between border-b border-[#E2BC6B]/15 relative z-40">
        <div className="flex items-center gap-2">
          {/* Botão do Sumário / Índice Lateral */}
          <button
            onClick={() => setIndexOpen(true)}
            title="Índice de páginas"
            className="p-2 rounded-lg transition-colors text-[#94A3B8] hover:text-[#F2ECE1] hover:bg-[#122044]/60"
          >
            <List className="w-4 h-4" />
          </button>

          {/* Botão de Música Ambiente */}
          <button
            onClick={toggleAudio}
            title={isPlayingAudio ? 'Silenciar melodia' : 'Tocar melodia suave'}
            className={`p-2 rounded-lg transition-all flex items-center gap-1.5 text-xs font-mono ${isPlayingAudio
                ? 'bg-[#E2BC6B]/20 text-[#E2BC6B] border border-[#E2BC6B]/30 shadow-[0_0_12px_rgba(226,188,107,0.2)]'
                : 'text-[#94A3B8] hover:text-[#F2ECE1] hover:bg-[#122044]/60'
              }`}
          >
            {isPlayingAudio ? (
              <>
                <Volume2 className="w-4 h-4 animate-pulse text-[#E2BC6B]" />
                <span className="hidden sm:inline text-[10px]">Melodia</span>
              </>
            ) : (
              <VolumeX className="w-4 h-4 opacity-60" />
            )}
          </button>
        </div>

        <div className="flex items-center gap-2 pr-12">
          <DiaryNotificationsBell
            entries={sortedEntries}
            viewerRole={isAuthorPreview ? 'owner' : userRole}
            onRefresh={onRefresh}
            onSelectEntry={(entryId) => {
              const idx = sortedEntries.findIndex((e) => e.id === entryId);
              if (idx !== -1) setCurrentIndex(idx);
            }}
          />

          {/* Botão Escrever Carta (disponível para a parceira) */}
          {userRole === 'partner' && (
            <button
              onClick={() => openWriteModal()}
              className="flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-[#A5C8FF]/40 bg-[#122044]/80 hover:bg-[#1A2E5E] text-xs font-serif italic text-[#A5C8FF] hover:text-[#D4E4FF] transition-all shadow-[0_0_12px_rgba(165,200,255,0.15)] active:scale-95"
            >
              <Feather className="w-3.5 h-3.5" />
              <span>Escrever carta</span>
            </button>
          )}

          {/* Se for pré-visualização do autor */}
          {isAuthorPreview && onExitPreview && (
            <button
              onClick={onExitPreview}
              className="text-xs px-3 py-1.5 rounded-lg bg-[#122044] text-[#E2BC6B] border border-[#E2BC6B]/40 hover:bg-[#1A2E5E] hover:text-[#F8E7B9] transition-colors font-sans shadow-xs"
            >
              Voltar ao Estúdio
            </button>
          )}

          {/* Botão de Diagramação / Impressão de Livro */}
          <button
            onClick={() => setPrintModalOpen(true)}
            title="Exportar Livro para Impressão / PDF"
            className="p-2 rounded-lg text-[#94A3B8] hover:text-[#E2BC6B] hover:bg-[#122044]/60 transition-all"
          >
            <Printer className="w-4 h-4" />
          </button>
        </div>
      </header>

      {/* Conteúdo da Carta / Página Folheada */}
      <main className="w-full max-w-xl mx-auto flex-1 flex flex-col justify-start px-4 sm:px-6 py-6 transition-opacity duration-150 relative z-10">
        {/* Banner de Lembranças de Hoje (Há 1 mês / 1 ano) */}
        {sortedEntries.length > 0 && (
          <TodayMemoriesBanner
            entries={sortedEntries}
            currentEntryId={currentEntry?.id}
            onSelectEntry={(entry) => {
              const idx = sortedEntries.findIndex((e) => e.id === entry.id);
              if (idx !== -1) setCurrentIndex(idx);
            }}
          />
        )}

        {sortedEntries.length === 0 ? (
          <div className="flex-1 flex flex-col items-center justify-center text-center py-20 p-8 rounded-2xl bg-[#0B142A]/86 backdrop-blur-md border border-[#E2BC6B]/20 shadow-[0_16px_50px_rgba(0,0,0,0.5)]">
            <BookOpen className="w-8 h-8 text-[#E2BC6B]/40 mb-4" />
            <h2 className="font-serif text-xl mb-2 font-normal text-[#F2ECE1]">
              O caderno ainda está em branco
            </h2>
            <p className="text-sm text-[#94A3B8] max-w-xs font-serif italic">
              Nenhuma carta foi liberada para esta data. A primeira página
              chegará em breve.
            </p>
            {userRole === 'partner' && (
              <button
                onClick={() => openWriteModal()}
                className="mt-6 inline-flex items-center gap-2 px-4 py-2 rounded-xl bg-[#122044] text-[#A5C8FF] border border-[#A5C8FF]/40 text-xs font-serif hover:bg-[#1A2E5E] transition-all"
              >
                <Feather className="w-4 h-4" />
                <span>Escrever a primeira página</span>
              </button>
            )}
          </div>
        ) : currentEntry ? (
          <article
            className={`relative flex-1 flex flex-col justify-between p-6 sm:p-8 rounded-2xl bg-[#0B142A]/86 backdrop-blur-md transition-all duration-300 ${isOwnerEntry
                ? 'border border-[#E2BC6B]/25 shadow-[0_16px_50px_rgba(0,0,0,0.55)]'
                : 'border border-[#A5C8FF]/30 shadow-[0_16px_50px_rgba(15,25,60,0.5)]'
              } ${pageTransition === 'next'
                ? 'transform -rotate-1 translate-x-2 opacity-50 scale-[0.98]'
                : pageTransition === 'prev'
                  ? 'transform rotate-1 -translate-x-2 opacity-50 scale-[0.98]'
                  : 'transform rotate-0 translate-x-0 opacity-100 scale-100'
              }`}
            style={{ perspective: '1200px' }}
          >
            {/* Selo de Cera Virtual */}
            {!unsealedPages[currentEntry.id] && (
              <WaxSealOverlay
                authorRole={currentEntry.author_role}
                title={currentEntry.title}
                dateStr={formatDateExtenso(currentEntry.publish_date)}
                hasAudio={!!currentEntry.audio_url}
                onUnseal={() => {
                  setUnsealedPages((prev) => ({ ...prev, [currentEntry.id]: true }));
                }}
              />
            )}

            <div>
              {/* Metadados no topo da página: Número da página, Selo Poético (Estrela / Lua) e Data */}
              <div
                className={`flex items-center justify-between mb-8 pb-3 border-b ${isOwnerEntry ? 'border-[#E2BC6B]/15' : 'border-[#A5C8FF]/20'
                  }`}
              >
                <div className="flex items-center gap-2">
                  <span
                    className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-mono border ${isOwnerEntry
                        ? 'bg-[#E2BC6B]/10 text-[#E2BC6B] border-[#E2BC6B]/30'
                        : 'bg-[#A5C8FF]/10 text-[#A5C8FF] border-[#A5C8FF]/35'
                      }`}
                    title={isOwnerEntry ? 'Carta da Estrela' : 'Carta da Lua'}
                  >
                    <span>{isOwnerEntry ? '✨' : '🌙'}</span>
                    <span className="text-[10px] tracking-wider uppercase font-serif">
                      {isOwnerEntry ? 'Estrela' : 'Lua'}
                    </span>
                  </span>
                  {currentEntry.mood && (() => {
                    const m = DIARY_MOODS.find((x) => x.id === currentEntry.mood);
                    return m ? (
                      <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-serif bg-white/5 text-[#F2ECE1] border border-white/10">
                        <span>{m.emoji}</span>
                        <span>{m.label}</span>
                      </span>
                    ) : null;
                  })()}

                  {currentEntry.status === 'draft' && (
                    <span className="text-[10px] font-mono text-amber-300 bg-amber-950/40 px-2 py-0.5 rounded-full border border-amber-700/40">
                      Rascunho
                    </span>
                  )}
                </div>

                <div className="flex items-center gap-3">
                  <time
                    dateTime={currentEntry.publish_date}
                    className={`font-serif text-xs italic capitalize tracking-wide ${isOwnerEntry ? 'text-[#E2BC6B]' : 'text-[#A5C8FF]'
                      }`}
                  >
                    {formatDateExtenso(currentEntry.publish_date)}
                  </time>

                  <span className="font-serif text-xs tracking-widest uppercase text-[#94A3B8]/70">
                    Pág. {currentIndex + 1}
                  </span>
                </div>
              </div>

              {/* Título da carta */}
              {currentEntry.title && (
                <h1
                  className={`font-serif text-2xl sm:text-3xl font-medium tracking-tight mb-8 leading-snug ${isOwnerEntry ? 'text-[#E2BC6B]' : 'text-[#A5C8FF]'
                    }`}
                >
                  {currentEntry.title}
                </h1>
              )}

              {/* Fotografias coladas no Diário (Polaroid Celestial · 1 ou múltiplas) */}
              {(() => {
                const photos =
                  currentEntry.image_urls && currentEntry.image_urls.length > 0
                    ? currentEntry.image_urls
                    : currentEntry.image_url
                      ? [currentEntry.image_url]
                      : [];
                if (photos.length === 0) return null;
                return (
                  <div
                    className={
                      photos.length === 1
                        ? 'relative my-8 group flex flex-col items-center'
                        : 'my-8 grid grid-cols-1 sm:grid-cols-2 gap-4'
                    }
                  >
                    {photos.map((photoUrl, idx) => (
                      <div
                        key={`${photoUrl}_${idx}`}
                        onClick={() => setSelectedPhoto(photoUrl)}
                        className={`relative p-3 pb-5 rounded-xs shadow-2xl border border-[#1E2E52] bg-[#070D1E] transition-transform duration-300 hover:rotate-0 cursor-zoom-in shadow-black/70 ${
                          photos.length === 1
                            ? 'max-w-sm w-full mx-auto -rotate-1'
                            : idx % 2 === 0
                              ? '-rotate-1'
                              : 'rotate-1'
                        }`}
                      >
                        <div
                          className={`absolute -top-3 left-1/2 -translate-x-1/2 w-16 h-5 backdrop-blur-xs border rotate-1 shadow-xs pointer-events-none ${isOwnerEntry
                              ? 'bg-[#E2BC6B]/20 border-[#E2BC6B]/30'
                              : 'bg-[#A5C8FF]/20 border-[#A5C8FF]/30'
                            }`}
                        />
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src={photoUrl}
                          alt={currentEntry.title || `Foto ${idx + 1}`}
                          className="w-full max-h-80 object-cover rounded-xs border border-white/5"
                        />
                        <div className="mt-2.5 flex items-center justify-between text-[11px] font-serif italic text-[#94A3B8] px-1">
                          <span>{photos.length > 1 ? `Foto ${idx + 1}` : `Página ${currentIndex + 1}`}</span>
                          <span className="flex items-center gap-1 hover:text-[#F2ECE1] transition-colors">
                            <Maximize2 className="w-3 h-3" />
                            Ampliar
                          </span>
                        </div>
                      </div>
                    ))}
                  </div>
                );
              })()}

              {/* Links de Vídeos (TikTok, Instagram, YouTube) */}
              {currentEntry.video_links && currentEntry.video_links.length > 0 && (
                <DiaryVideoLinksViewer videoLinks={currentEntry.video_links} />
              )}

              {/* Áudio da Carta */}
              {currentEntry.audio_url && (
                <DiaryAudioPlayer src={currentEntry.audio_url} />
              )}

              {/* Texto da Carta: Creme quente (#F2ECE1) com line-height editorial confortável (1.8) */}
              {currentEntry.content && (
                <div className="font-serif text-base sm:text-lg leading-[1.8] sm:leading-[1.85] tracking-wide whitespace-pre-line text-[#F2ECE1] selection:bg-[#E2BC6B]/25 space-y-4">
                  {currentEntry.content}
                </div>
              )}

              {/* Anotações à Margem (Marginalia) */}
              <MarginaliaNotes
                entryId={currentEntry.id}
                notes={currentEntry.notes || []}
                userRole={userRole}
                allEntries={sortedEntries}
                onRefresh={onRefresh}
              />
            </div>

            {/* Rodapé da Página: Ações de autoria e Carimbo de Coração */}
            <div
              className={`mt-14 pt-6 border-t flex flex-wrap items-center justify-between gap-3 ${isOwnerEntry ? 'border-[#E2BC6B]/15' : 'border-[#A5C8FF]/20'
                }`}
            >
              <div className="flex items-center gap-3">
                {/* Botões de Ação da Autora (Editar / Excluir se for carta própria) */}
                {isOwnEntry && userRole === 'partner' ? (
                  <div className="flex items-center gap-2">
                    <button
                      onClick={() => openWriteModal(currentEntry)}
                      className="flex items-center gap-1 px-3 py-1.5 rounded-lg bg-[#122044] text-[#A5C8FF] hover:bg-[#1A2E5E] text-xs font-serif transition-colors border border-[#A5C8FF]/30"
                      title="Editar sua carta"
                    >
                      <Edit3 className="w-3.5 h-3.5" />
                      <span>Editar</span>
                    </button>

                    <button
                      onClick={() => handleDeletePartnerEntry(currentEntry.id)}
                      disabled={deletingId === currentEntry.id}
                      className="p-1.5 rounded-lg text-rose-400 hover:bg-rose-950/40 transition-colors"
                      title="Excluir sua carta"
                    >
                      <Trash2 className="w-3.5 h-3.5" />
                    </button>
                  </div>
                ) : (
                  <div className="flex items-center gap-2 text-xs font-serif italic text-[#94A3B8]/70">
                    <Feather
                      className={`w-3.5 h-3.5 ${isOwnerEntry ? 'text-[#E2BC6B]/60' : 'text-[#A5C8FF]/60'}`}
                    />
                    <span>Páginas de cada dia</span>
                  </div>
                )}

                {/* Botão de Relacrar Página com Cera */}
                <button
                  onClick={() =>
                    setUnsealedPages((prev) => ({ ...prev, [currentEntry.id]: false }))
                  }
                  className="flex items-center gap-1 text-[11px] font-serif text-[#94A3B8]/60 hover:text-[#E2BC6B] transition-colors"
                  title="Relacrar página com cera"
                >
                  <Flame className="w-3 h-3 text-[#E2BC6B]/70" />
                  <span>Relacrar</span>
                </button>
              </div>

              {/* Botão de Coração / Confirmação de Leitura com Horário Silencioso */}
              {isOwnEntry ? (
                // Se for a própria carta, exibe status de leitura com horário poético
                <div className="flex flex-col items-end">
                  <div
                    className={`flex items-center gap-1.5 px-3.5 py-1.5 rounded-full border text-xs font-serif italic ${pageInteractions[currentEntry.id]?.liked
                        ? 'border-[#E2BC6B]/50 bg-[#E2BC6B]/10 text-[#E2BC6B]'
                        : pageInteractions[currentEntry.id]?.read
                          ? 'border-emerald-700/50 bg-emerald-950/20 text-emerald-300'
                          : 'border-[#1E2E52] text-[#94A3B8]/60 bg-[#070D1E]/40'
                      }`}
                  >
                    <Heart
                      className={`w-3.5 h-3.5 ${pageInteractions[currentEntry.id]?.liked
                          ? 'fill-[#E2BC6B] text-[#E2BC6B]'
                          : 'stroke-[1.5]'
                        }`}
                    />
                    <span>
                      {pageInteractions[currentEntry.id]?.liked
                        ? 'Guardado com amor'
                        : pageInteractions[currentEntry.id]?.read
                          ? 'Lida'
                          : 'Aguardando leitura'}
                    </span>
                  </div>
                  {currentEntry.read_at && (
                    <span className="font-mono text-[9px] text-[#94A3B8]/70 mt-1 italic tracking-wide">
                      {formatReadReceipt(currentEntry.read_at)}
                    </span>
                  )}
                </div>
              ) : (
                // Se for carta do outro, permite curtir e enviar reação rápida
                <div className="flex flex-wrap items-center gap-2">
                  <div className="flex items-center gap-1 px-2 py-1 rounded-full bg-[#070D1E]/70 border border-[#1E2E52]">
                    {DIARY_REACTIONS.map((emoji) => {
                      const active = pageInteractions[currentEntry.id]?.reaction === emoji;
                      return (
                        <button
                          key={emoji}
                          type="button"
                          onClick={() => handleReaction(emoji)}
                          title={`Reagir com ${emoji}`}
                          className={`w-7 h-7 rounded-full flex items-center justify-center text-sm transition-all active:scale-90 ${
                            active
                              ? 'bg-[#E2BC6B]/25 border border-[#E2BC6B] scale-110 shadow-[0_0_10px_rgba(226,188,107,0.3)]'
                              : 'hover:bg-white/10 opacity-75 hover:opacity-100'
                          }`}
                        >
                          {emoji}
                        </button>
                      );
                    })}
                  </div>
                  <button
                    onClick={handleLike}
                    title={
                      pageInteractions[currentEntry.id]?.liked
                        ? 'Guardado no coração'
                        : 'Marcar com carinho'
                    }
                    className={`group flex items-center gap-2 px-4 py-2 rounded-full border transition-all duration-300 active:scale-95 ${pageInteractions[currentEntry.id]?.liked
                        ? 'border-[#E2BC6B]/60 bg-[#E2BC6B]/15 text-[#E2BC6B] shadow-[0_0_15px_rgba(226,188,107,0.25)]'
                        : 'border-[#1E2E52] hover:border-[#E2BC6B]/40 text-[#94A3B8] hover:text-[#F2ECE1] bg-[#070D1E]/60'
                      }`}
                  >
                    <Heart
                      className={`w-4 h-4 transition-transform group-hover:scale-110 ${pageInteractions[currentEntry.id]?.liked
                          ? 'fill-[#E2BC6B] text-[#E2BC6B] scale-105'
                          : 'stroke-[1.5]'
                        }`}
                    />
                    <span className="text-xs font-serif italic">
                      {pageInteractions[currentEntry.id]?.liked ? 'Guardado' : 'Ler'}
                    </span>
                  </button>
                </div>
              )}
            </div>
          </article>
        ) : null}
      </main>

      {/* Controles de Navegação Inferiores (Anterior / Próxima) */}
      <footer className="w-full max-w-xl mx-auto px-6 py-4 flex items-center justify-between border-t border-[#E2BC6B]/15 select-none relative z-10">
        <button
          onClick={goToPrevPage}
          disabled={currentIndex === 0}
          className={`flex items-center gap-1.5 text-xs font-serif italic py-2 px-3 rounded-lg transition-colors ${currentIndex === 0
              ? 'opacity-20 cursor-not-allowed text-[#94A3B8]'
              : 'hover:bg-[#122044] text-[#E2BC6B] hover:text-[#F8E7B9]'
            }`}
        >
          <ChevronLeft className="w-4 h-4" />
          <span>Anterior</span>
        </button>

        <span className="text-[11px] font-mono text-[#94A3B8]/60">
          {sortedEntries.length > 0
            ? `${currentIndex + 1} / ${sortedEntries.length}`
            : '0 / 0'}
        </span>

        <button
          onClick={goToNextPage}
          disabled={currentIndex >= sortedEntries.length - 1}
          className={`flex items-center gap-1.5 text-xs font-serif italic py-2 px-3 rounded-lg transition-colors ${currentIndex >= sortedEntries.length - 1
              ? 'opacity-20 cursor-not-allowed text-[#94A3B8]'
              : 'hover:bg-[#122044] text-[#E2BC6B] hover:text-[#F8E7B9]'
            }`}
        >
          <span>Próxima</span>
          <ChevronRight className="w-4 h-4" />
        </button>
      </footer>

      {/* Modal / Slide de Escrita para a Parceira */}
      {writeModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 sm:p-6">
          <div
            onClick={closeWriteModal}
            className="fixed inset-0 bg-black/80 backdrop-blur-sm transition-opacity"
          />

          <div className="relative z-10 w-full max-w-lg max-h-[90vh] overflow-y-auto rounded-2xl bg-[#0B142A] border border-[#A5C8FF]/30 p-5 sm:p-6 shadow-[0_20px_60px_rgba(0,0,0,0.8)] animate-in fade-in zoom-in-95 duration-200">
            <div className="flex items-center justify-between mb-4 pb-2 border-b border-[#A5C8FF]/20">
              <h2 className="font-serif text-lg font-medium flex items-center gap-2 text-[#F2ECE1]">
                <span>🌙</span>
                <span>{editingEntryId ? 'Editar sua Carta' : 'Escrever para o Diário'}</span>
              </h2>
              <button
                type="button"
                onClick={closeWriteModal}
                className="text-xs font-mono text-[#94A3B8] hover:text-[#F2ECE1] p-1"
              >
                ✕
              </button>
            </div>

            <form
              onSubmit={(e) => {
                e.preventDefault();
                handleSavePartnerEntry('published');
              }}
              className="space-y-4"
            >
              {/* Título opcional */}
              <div>
                <label className="block text-[11px] font-mono uppercase tracking-wider text-[#A5C8FF]/80 mb-1">
                  Título da Carta <span className="opacity-50">(opcional)</span>
                </label>
                <input
                  type="text"
                  value={formTitle}
                  onChange={(e) => setFormTitle(e.target.value)}
                  placeholder="Ex: Do meu cantinho para você..."
                  className="w-full px-3.5 py-2.5 rounded-xl bg-[#070D1E] border border-[#1E2E52] text-sm font-serif placeholder-[#64748B] text-[#F2ECE1] focus:outline-hidden focus:border-[#A5C8FF]"
                />
              </div>

              {/* Múltiplas Fotos & Vídeos */}
              <DiaryMultiPhotoUploader imageUrls={formImageUrls} onChange={setFormImageUrls} accent="blue" />
              <DiaryVideoLinksInput videoLinks={formVideoLinks} onChange={setFormVideoLinks} accent="blue" />

              {/* Humor da Página */}
              <div>
                <label className="block text-[11px] font-mono uppercase tracking-wider text-[#A5C8FF]/80 mb-2">
                  Humor da Página (Opcional)
                </label>
                <div className="flex flex-wrap gap-2">
                  {DIARY_MOODS.map((m) => {
                    const active = formMood === m.id;
                    return (
                      <button
                        key={m.id}
                        type="button"
                        onClick={() => setFormMood(active ? '' : m.id)}
                        className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-serif border transition-all ${
                          active
                            ? 'bg-[#A5C8FF]/20 text-[#A5C8FF] border-[#A5C8FF]'
                            : 'bg-[#070D1E] text-[#94A3B8] border-[#1E2E52] hover:border-[#A5C8FF]/40'
                        }`}
                      >
                        <span>{m.emoji}</span>
                        <span>{m.label}</span>
                      </button>
                    );
                  })}
                </div>
              </div>

              {/* Áudio da carta */}
              <DiaryAudioRecorder audioUrl={formAudioUrl} onChange={setFormAudioUrl} />

              {/* Conteúdo da carta */}
              <div>
                <label className="block text-[11px] font-mono uppercase tracking-wider text-[#A5C8FF]/80 mb-1">
                  O que o coração quer dizer?
                </label>
                <textarea
                  rows={8}
                  value={formContent}
                  onChange={(e) => setFormContent(e.target.value)}
                  placeholder="Escreva com tranquilidade. Cada palavra ficará guardada nas páginas do nosso caderno..."
                  autoFocus
                  className="w-full p-4 rounded-xl bg-[#070D1E] border border-[#1E2E52] text-base font-serif leading-relaxed placeholder-[#64748B] text-[#F2ECE1] focus:outline-hidden focus:border-[#A5C8FF] resize-y"
                />
              </div>

              {/* Ações do Formulário */}
              <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2 pt-2">
                <button
                  type="submit"
                  disabled={savingPost || (!formContent.trim() && !formAudioUrl.trim() && formVideoLinks.length === 0)}
                  className="flex-1 py-3 px-4 rounded-xl bg-gradient-to-r from-[#1E3A70] to-[#122044] text-[#D4E4FF] border border-[#A5C8FF]/40 hover:border-[#A5C8FF] hover:shadow-[0_0_15px_rgba(165,200,255,0.25)] font-serif text-sm transition-all flex items-center justify-center gap-2 disabled:opacity-50"
                >
                  {savingPost ? (
                    <div className="w-4 h-4 border-2 border-white border-t-transparent rounded-full animate-spin" />
                  ) : (
                    <span>Guardar no diário ✨</span>
                  )}
                </button>

                <button
                  type="button"
                  onClick={() => handleSavePartnerEntry('draft')}
                  disabled={savingPost || (!formContent.trim() && !formAudioUrl.trim() && formVideoLinks.length === 0)}
                  className="py-3 px-4 rounded-xl border border-[#1E2E52] text-xs font-mono text-[#94A3B8] hover:text-[#F2ECE1] hover:bg-[#122044] disabled:opacity-50"
                >
                  Salvar rascunho
                </button>

                <button
                  type="button"
                  onClick={closeWriteModal}
                  className="py-3 px-4 rounded-xl border border-transparent text-xs font-mono text-[#94A3B8] hover:text-[#F2ECE1]"
                >
                  Cancelar
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Drawer Lateral do Índice de Páginas */}
      <DiaryIndexDrawer
        isOpen={indexOpen}
        onClose={() => setIndexOpen(false)}
        sortedEntries={sortedEntries}
        filteredEntries={filteredEntries}
        currentIndex={currentIndex}
        authorFilter={authorFilter}
        setAuthorFilter={setAuthorFilter}
        mediaFilter={mediaFilter}
        setMediaFilter={setMediaFilter}
        pageInteractions={pageInteractions}
        onSelectPage={(idx) => setCurrentIndex(idx)}
        onOpenPrint={() => setPrintModalOpen(true)}
        formatDateExtenso={formatDateExtenso}
      />

      {/* Lightbox Noturno para Fotos com Zoom */}
      <PhotoLightbox
        imageUrl={selectedPhoto}
        title={currentEntry?.title}
        dateStr={currentEntry ? formatDateExtenso(currentEntry.publish_date) : undefined}
        isOpen={!!selectedPhoto}
        onClose={() => setSelectedPhoto(null)}
      />

      {/* Modal de Diagramação e Impressão para Livro Físico */}
      <BookPrintModal
        entries={sortedEntries}
        isOpen={printModalOpen}
        onClose={() => setPrintModalOpen(false)}
      />
    </div>
  );
}
