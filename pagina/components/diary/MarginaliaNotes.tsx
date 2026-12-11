'use client';

import React, { useEffect, useRef, useState } from 'react';
import { DiaryNote, DiaryRole, Entry } from '@/lib/diary-types';
import { ArrowRightLeft, Check, CornerUpLeft, Heart, Image as ImageIcon, MessageSquareQuote, Pencil, Plus, Trash2, Send, X } from 'lucide-react';
import { DiaryAudioPlayer, DiaryAudioRecorder } from './DiaryAudioControls';
import { PhotoLightbox } from './PhotoLightbox';

interface MarginaliaNotesProps {
  entryId: string;
  notes: DiaryNote[];
  userRole?: DiaryRole;
  allEntries?: Entry[];
  onRefresh?: () => Promise<void>;
}

export function MarginaliaNotes({
  entryId,
  notes,
  userRole = 'partner',
  allEntries = [],
  onRefresh,
}: MarginaliaNotesProps) {
  const [isOpen, setIsOpen] = useState(false);
  const [content, setContent] = useState('');
  const [audioUrl, setAudioUrl] = useState('');
  const [imageUrl, setImageUrl] = useState('');
  const [uploadingImage, setUploadingImage] = useState(false);
  const [lightboxUrl, setLightboxUrl] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const [deletingId, setDeletingId] = useState<string | null>(null);

  const [editingNoteId, setEditingNoteId] = useState<string | null>(null);
  const [editContent, setEditContent] = useState('');
  const [editAudioUrl, setEditAudioUrl] = useState('');
  const [editImageUrl, setEditImageUrl] = useState('');
  const [uploadingEditImage, setUploadingEditImage] = useState(false);
  const [savingEdit, setSavingEdit] = useState(false);

  const [transferNoteId, setTransferNoteId] = useState<string | null>(null);
  const [transferring, setTransferring] = useState(false);
  const [optimisticLikes, setOptimisticLikes] = useState<Record<string, DiaryRole[]>>({});
  const [replyTarget, setReplyTarget] = useState<DiaryNote | null>(null);
  const [unseenIds, setUnseenIds] = useState<Set<string>>(() => {
    const initial = new Set<string>();
    for (const n of notes) {
      if (n.author_role !== userRole && Array.isArray(n.seen_by) && !n.seen_by.includes(userRole)) {
        initial.add(n.id);
      }
    }
    return initial;
  });
  const markedSeenRef = useRef<string | null>(null);
  const formRef = useRef<HTMLFormElement | null>(null);

  useEffect(() => {
    const newUnseen = notes.filter(
      (n) => n.author_role !== userRole && Array.isArray(n.seen_by) && !n.seen_by.includes(userRole)
    );
    if (newUnseen.length === 0) return;

    setUnseenIds((prev) => {
      const next = new Set(prev);
      for (const n of newUnseen) next.add(n.id);
      return next;
    });

    const batchKey = `${entryId}:${newUnseen.map((n) => n.id).join(',')}`;
    if (markedSeenRef.current === batchKey) return;

    const timer = setTimeout(() => {
      markedSeenRef.current = batchKey;
      fetch(`/api/diary/entries/${entryId}/notes`, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action: 'mark_seen' }),
      }).catch(() => {});
    }, 1800);

    return () => clearTimeout(timer);
  }, [entryId, notes, userRole]);

  const startReply = (note: DiaryNote) => {
    setReplyTarget(note);
    setIsOpen(true);
    setTimeout(() => {
      formRef.current?.scrollIntoView({ behavior: 'smooth', block: 'center' });
    }, 60);
  };

  const handleToggleLike = async (note: DiaryNote) => {
    const currentLikes = optimisticLikes[note.id] ?? note.likes ?? [];
    const hasLiked = currentLikes.includes(userRole);
    const nextLikes = hasLiked
      ? currentLikes.filter((r) => r !== userRole)
      : [...currentLikes, userRole];

    setOptimisticLikes((prev) => ({ ...prev, [note.id]: nextLikes }));
    try {
      const res = await fetch(`/api/diary/entries/${entryId}/notes`, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          action: 'toggle_like',
          note_id: note.id,
        }),
      });
      if (res.ok && onRefresh) {
        await onRefresh();
      }
    } catch (err) {
      console.error('Erro ao curtir anotação:', err);
      setOptimisticLikes((prev) => ({ ...prev, [note.id]: currentLikes }));
    }
  };

  const handleTransferNote = async (targetEntryId: string) => {
    if (!transferNoteId || transferring) return;
    setTransferring(true);
    try {
      const res = await fetch(`/api/diary/entries/${entryId}/notes`, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          note_id: transferNoteId,
          target_entry_id: targetEntryId,
        }),
      });
      if (res.ok) {
        setTransferNoteId(null);
        if (onRefresh) await onRefresh();
      } else {
        const err = await res.json().catch(() => ({}));
        alert(err.error || 'Não foi possível transferir a anotação.');
      }
    } catch (err) {
      console.error('Falha ao transferir anotação:', err);
      alert('Erro ao transferir anotação.');
    } finally {
      setTransferring(false);
    }
  };

  const startEditNote = (note: DiaryNote) => {
    setEditingNoteId(note.id);
    setEditContent(note.content || '');
    setEditAudioUrl(note.audio_url || '');
    setEditImageUrl(note.image_url || '');
  };

  const cancelEditNote = () => {
    setEditingNoteId(null);
    setEditContent('');
    setEditAudioUrl('');
    setEditImageUrl('');
  };

  const handleEditImageUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setUploadingEditImage(true);
    try {
      const formData = new FormData();
      formData.append('file', file);
      const res = await fetch('/api/upload', { method: 'POST', body: formData });
      if (res.ok) {
        const data = await res.json();
        if (data.url) setEditImageUrl(data.url);
      }
    } catch (err) {
      console.error('Erro ao enviar imagem na edição:', err);
    } finally {
      setUploadingEditImage(false);
      e.target.value = '';
    }
  };

  const handleUpdateNote = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editingNoteId || savingEdit) return;
    if (!editContent.trim() && !editAudioUrl.trim() && !editImageUrl.trim()) return;

    setSavingEdit(true);
    try {
      const res = await fetch(`/api/diary/entries/${entryId}/notes`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          note_id: editingNoteId,
          content: editContent.trim(),
          audio_url: editAudioUrl.trim() || null,
          image_url: editImageUrl.trim() || null,
        }),
      });
      if (res.ok) {
        cancelEditNote();
        if (onRefresh) await onRefresh();
      }
    } catch (err) {
      console.error('Falha ao editar anotação:', err);
    } finally {
      setSavingEdit(false);
    }
  };

  const handleImageUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setUploadingImage(true);
    try {
      const formData = new FormData();
      formData.append('file', file);
      const res = await fetch('/api/upload', { method: 'POST', body: formData });
      if (res.ok) {
        const data = await res.json();
        if (data.url) setImageUrl(data.url);
      }
    } catch (err) {
      console.error('Erro ao enviar imagem da nota:', err);
    } finally {
      setUploadingImage(false);
      e.target.value = '';
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if ((!content.trim() && !audioUrl.trim() && !imageUrl.trim()) || submitting) return;

    setSubmitting(true);
    try {
      const res = await fetch(`/api/diary/entries/${entryId}/notes`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          content: content.trim(),
          audio_url: audioUrl.trim() || null,
          image_url: imageUrl.trim() || null,
          reply_to_id: replyTarget?.id || null,
          reply_preview: replyTarget
            ? (replyTarget.content?.trim() || (replyTarget.audio_url ? '🎵 Mensagem de áudio' : '📷 Foto')).slice(0, 140)
            : null,
          reply_author_role: replyTarget?.author_role || null,
        }),
      });

      if (res.ok) {
        setContent('');
        setAudioUrl('');
        setImageUrl('');
        setReplyTarget(null);
        setIsOpen(false);
        if (onRefresh) await onRefresh();
      }
    } catch (err) {
      console.error('Falha ao adicionar anotação:', err);
    } finally {
      setSubmitting(false);
    }
  };

  const handleDelete = async (noteId: string) => {
    if (deletingId) return;
    setDeletingId(noteId);
    try {
      const res = await fetch(`/api/diary/entries/${entryId}/notes?note_id=${noteId}`, {
        method: 'DELETE',
      });
      if (res.ok) {
        if (onRefresh) await onRefresh();
      }
    } catch (err) {
      console.error('Falha ao excluir anotação:', err);
    } finally {
      setDeletingId(null);
    }
  };

  return (
    <div className="mt-8 pt-6 border-t border-[#E2BC6B]/15">
      {/* Cabeçalho da Seção de Anotações */}
      <div className="flex items-center justify-between mb-4">
        <div className="flex items-center gap-2">
          <MessageSquareQuote className="w-4 h-4 text-[#E2BC6B]" />
          <span className="font-serif text-sm tracking-wide text-[#E2BC6B]">
            Anotações à Margem ({notes.length})
          </span>
          {unseenIds.size > 0 && (
            <span className="px-2 py-0.5 rounded-full text-[10px] font-mono font-semibold bg-amber-400/15 text-amber-300 border border-amber-400/35">
              {unseenIds.size} {unseenIds.size === 1 ? 'nova' : 'novas'}
            </span>
          )}
        </div>

        <button
          onClick={() => {
            if (isOpen) setReplyTarget(null);
            setIsOpen((prev) => !prev);
          }}
          className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-serif text-[#F2ECE1] bg-[#122044] hover:bg-[#1A2E62] border border-[#E2BC6B]/30 transition-all shadow-sm"
        >
          <Plus className="w-3.5 h-3.5 text-[#E2BC6B]" />
          <span>{isOpen ? 'Cancelar' : 'Anotar à Margem'}</span>
        </button>
      </div>

      {/* Formulário de Nova Anotação */}
      {isOpen && (
        <form ref={formRef} onSubmit={handleSubmit} className="mb-6 p-4 rounded-2xl bg-[#070D1E]/90 border border-[#E2BC6B]/30 space-y-3 animate-in fade-in">
          <p className="font-serif italic text-xs text-[#94A3B8]">
            {userRole === 'owner' ? '✨ Deixando nota como Estrela' : '🌙 Deixando nota como Lua'}
          </p>
          {replyTarget && (
            <div className="flex items-start justify-between gap-2 px-3 py-2 rounded-xl bg-[#0B142A] border-l-2 border-[#E2BC6B]/70 text-xs">
              <div className="min-w-0">
                <div className="font-mono text-[10px] text-[#E2BC6B] mb-0.5">
                  Respondendo a {replyTarget.author_role === 'owner' ? '✨ Estrela' : '🌙 Lua'}
                </div>
                <p className="font-serif italic text-[#94A3B8] truncate">
                  {replyTarget.content?.trim() || (replyTarget.audio_url ? '🎵 Mensagem de áudio' : '📷 Foto')}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setReplyTarget(null)}
                className="p-0.5 text-[#94A3B8] hover:text-white shrink-0"
                title="Cancelar resposta"
              >
                <X className="w-3.5 h-3.5" />
              </button>
            </div>
          )}
          <textarea
            value={content}
            onChange={(e) => setContent(e.target.value)}
            rows={3}
            placeholder="Escreva um pensamento que essa carta lhe despertou..."
            className="w-full px-3 py-2 rounded-xl bg-[#0B142A] border border-[#1E2E52] text-sm text-[#F2ECE1] placeholder-[#94A3B8]/50 focus:outline-none focus:border-[#E2BC6B]/60 transition-colors font-serif resize-none"
            autoFocus
          />
          <DiaryAudioRecorder audioUrl={audioUrl} onChange={setAudioUrl} compact />
          {imageUrl ? (
            <div className="relative inline-block">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img
                src={imageUrl}
                alt="Imagem da anotação"
                className="h-24 w-24 object-cover rounded-xl border border-[#E2BC6B]/35"
              />
              <button
                type="button"
                onClick={() => setImageUrl('')}
                className="absolute -top-2 -right-2 p-1 rounded-full bg-black/80 text-rose-400 border border-white/10"
              >
                <X className="w-3 h-3" />
              </button>
            </div>
          ) : (
            <label className="inline-flex items-center gap-2 px-3 py-2 rounded-xl border border-dashed border-[#1E2E52] bg-[#0B142A]/70 hover:bg-[#122044] cursor-pointer text-xs font-serif text-[#94A3B8]">
              {uploadingImage ? (
                <div className="w-3.5 h-3.5 border-2 border-[#E2BC6B] border-t-transparent rounded-full animate-spin" />
              ) : (
                <ImageIcon className="w-3.5 h-3.5 text-[#E2BC6B]" />
              )}
              <span>{uploadingImage ? 'Enviando foto...' : 'Anexar foto na nota'}</span>
              <input
                type="file"
                accept="image/*"
                disabled={uploadingImage}
                onChange={handleImageUpload}
                className="hidden"
              />
            </label>
          )}
          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={() => setIsOpen(false)}
              className="px-3 py-1.5 rounded-xl text-xs font-serif text-[#94A3B8] hover:text-[#F2ECE1] transition-colors"
            >
              Fechar
            </button>
            <button
              type="submit"
              disabled={submitting || (!content.trim() && !audioUrl.trim() && !imageUrl.trim())}
              className="inline-flex items-center gap-1.5 px-4 py-1.5 rounded-xl text-xs font-serif text-[#0B1021] bg-gradient-to-r from-[#E2BC6B] to-[#F3D58C] font-semibold hover:brightness-110 disabled:opacity-50 transition-all shadow-md"
            >
              <Send className="w-3 h-3" />
              <span>{submitting ? 'Salvando...' : 'Fixar Nota'}</span>
            </button>
          </div>
        </form>
      )}

      {/* Lista de Notas à Margem */}
      {notes.length === 0 ? (
        <p className="font-serif italic text-xs text-[#94A3B8]/60 text-center py-2">
          Nenhuma anotação nesta página ainda. Toque em &quot;Anotar à Margem&quot; para deixar um bilhetinho.
        </p>
      ) : (
        <div className="space-y-3">
          {notes.map((note) => {
            const isNoteOwner = note.author_role === 'owner';
            const canDelete = note.author_role === userRole;
            const isUnseen = unseenIds.has(note.id);

            const dateLabel = new Date(note.created_at).toLocaleDateString('pt-BR', {
              day: '2-digit',
              month: '2-digit',
              hour: '2-digit',
              minute: '2-digit',
            });

            return (
              <div
                id={`note-${note.id}`}
                key={note.id}
                className={`group relative p-3.5 rounded-2xl border transition-all ${
                  isUnseen
                    ? 'bg-amber-400/[0.07] border-amber-400/50 shadow-[0_0_20px_rgba(251,191,36,0.08)]'
                    : isNoteOwner
                      ? 'bg-[#E2BC6B]/5 border-[#E2BC6B]/25 hover:border-[#E2BC6B]/40'
                      : 'bg-[#A5C8FF]/5 border-[#A5C8FF]/25 hover:border-[#A5C8FF]/40'
                }`}
              >
                <div className="flex items-center justify-between gap-2 mb-1.5">
                  <div className="flex items-center gap-1.5 flex-wrap">
                    <span className="text-sm">{isNoteOwner ? '✨' : '🌙'}</span>
                    <span
                      className={`font-mono text-[11px] tracking-wider font-semibold ${
                        isNoteOwner ? 'text-[#E2BC6B]' : 'text-[#A5C8FF]'
                      }`}
                    >
                      {isNoteOwner ? 'Estrela' : 'Lua'}
                    </span>
                    <span className="text-[10px] font-mono text-[#94A3B8]/60">
                      • {dateLabel}{note.edited_at ? ' (editada)' : ''}
                    </span>
                    {isUnseen && (
                      <span className="px-1.5 py-0.5 rounded-full text-[9.5px] font-mono font-bold uppercase tracking-wider bg-amber-400/20 text-amber-300 border border-amber-400/40">
                        Nova
                      </span>
                    )}
                  </div>

                  {canDelete && (
                    <div className="flex items-center gap-1">
                      {allEntries.length > 1 && (
                        <button
                          type="button"
                          onClick={() => setTransferNoteId(note.id)}
                          className="opacity-60 hover:opacity-100 p-1 rounded-lg text-[#A5C8FF] hover:bg-[#A5C8FF]/10 transition-all"
                          title="Transferir para outra carta"
                        >
                          <ArrowRightLeft className="w-3.5 h-3.5" />
                        </button>
                      )}
                      <button
                        type="button"
                        onClick={() => (editingNoteId === note.id ? cancelEditNote() : startEditNote(note))}
                        className="opacity-60 hover:opacity-100 p-1 rounded-lg text-[#E2BC6B] hover:bg-[#E2BC6B]/10 transition-all"
                        title="Editar anotação"
                      >
                        <Pencil className="w-3.5 h-3.5" />
                      </button>
                      <button
                        type="button"
                        onClick={() => handleDelete(note.id)}
                        disabled={deletingId === note.id}
                        className="opacity-60 hover:opacity-100 p-1 rounded-lg text-rose-400 hover:bg-rose-500/10 transition-all"
                        title="Excluir anotação"
                      >
                        <Trash2 className="w-3.5 h-3.5" />
                      </button>
                    </div>
                  )}
                </div>

                {editingNoteId === note.id ? (
                  <form onSubmit={handleUpdateNote} className="pl-5 pt-1 space-y-2.5">
                    <textarea
                      value={editContent}
                      onChange={(e) => setEditContent(e.target.value)}
                      rows={3}
                      placeholder="Edite sua anotação..."
                      className="w-full px-3 py-2 rounded-xl bg-[#0B142A] border border-[#E2BC6B]/40 text-sm text-[#F2ECE1] placeholder-[#94A3B8]/50 focus:outline-none focus:border-[#E2BC6B] font-serif resize-none"
                      autoFocus
                    />
                    <DiaryAudioRecorder audioUrl={editAudioUrl} onChange={setEditAudioUrl} compact />
                    {editImageUrl ? (
                      <div className="relative inline-block">
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src={editImageUrl}
                          alt="Imagem da anotação"
                          className="h-24 w-24 object-cover rounded-xl border border-[#E2BC6B]/35"
                        />
                        <button
                          type="button"
                          onClick={() => setEditImageUrl('')}
                          className="absolute -top-2 -right-2 p-1 rounded-full bg-black/80 text-rose-400 border border-white/10"
                        >
                          <X className="w-3 h-3" />
                        </button>
                      </div>
                    ) : (
                      <label className="inline-flex items-center gap-2 px-3 py-1.5 rounded-xl border border-dashed border-[#1E2E52] bg-[#0B142A]/70 hover:bg-[#122044] cursor-pointer text-xs font-serif text-[#94A3B8]">
                        {uploadingEditImage ? (
                          <div className="w-3.5 h-3.5 border-2 border-[#E2BC6B] border-t-transparent rounded-full animate-spin" />
                        ) : (
                          <ImageIcon className="w-3.5 h-3.5 text-[#E2BC6B]" />
                        )}
                        <span>{uploadingEditImage ? 'Enviando foto...' : 'Anexar foto'}</span>
                        <input
                          type="file"
                          accept="image/*"
                          disabled={uploadingEditImage}
                          onChange={handleEditImageUpload}
                          className="hidden"
                        />
                      </label>
                    )}
                    <div className="flex justify-end gap-2">
                      <button
                        type="button"
                        onClick={cancelEditNote}
                        className="px-3 py-1.5 rounded-xl text-xs font-serif text-[#94A3B8] hover:text-[#F2ECE1]"
                      >
                        Cancelar
                      </button>
                      <button
                        type="submit"
                        disabled={savingEdit || (!editContent.trim() && !editAudioUrl.trim() && !editImageUrl.trim())}
                        className="inline-flex items-center gap-1 px-3.5 py-1.5 rounded-xl text-xs font-serif text-[#0B1021] bg-gradient-to-r from-[#E2BC6B] to-[#F3D58C] font-semibold hover:brightness-110 disabled:opacity-50"
                      >
                        <Check className="w-3.5 h-3.5" />
                        <span>{savingEdit ? 'Salvando...' : 'Salvar'}</span>
                      </button>
                    </div>
                  </form>
                ) : (
                  <>
                    {(note.reply_preview || note.reply_to_id) && (
                      <button
                        type="button"
                        onClick={() => {
                          if (!note.reply_to_id) return;
                          document
                            .getElementById(`note-${note.reply_to_id}`)
                            ?.scrollIntoView({ behavior: 'smooth', block: 'center' });
                        }}
                        className={`ml-5 mb-2 w-[calc(100%-1.25rem)] text-left px-3 py-1.5 rounded-xl bg-black/25 border-l-2 transition-colors hover:bg-black/40 ${
                          note.reply_author_role === 'owner'
                            ? 'border-[#E2BC6B]/70'
                            : 'border-[#A5C8FF]/70'
                        }`}
                      >
                        <div className="font-mono text-[10px] text-[#94A3B8]">
                          Em resposta a{' '}
                          <span
                            className={
                              note.reply_author_role === 'owner' ? 'text-[#E2BC6B]' : 'text-[#A5C8FF]'
                            }
                          >
                            {note.reply_author_role === 'owner' ? '✨ Estrela' : '🌙 Lua'}
                          </span>
                        </div>
                        {note.reply_preview && (
                          <p className="font-serif italic text-xs text-[#94A3B8] truncate">
                            {note.reply_preview}
                          </p>
                        )}
                      </button>
                    )}
                    {note.content && (
                      <p className="font-serif text-sm text-[#F2ECE1] leading-relaxed whitespace-pre-wrap pl-5">
                        {note.content}
                      </p>
                    )}
                    {note.image_url && (
                      <div className="pl-5 mt-2">
                        <button
                          type="button"
                          onClick={() => setLightboxUrl(note.image_url || null)}
                          className="block rounded-xl overflow-hidden border border-[#E2BC6B]/25 hover:border-[#E2BC6B]/60 transition-all"
                        >
                          {/* eslint-disable-next-line @next/next/no-img-element */}
                          <img
                            src={note.image_url}
                            alt="Imagem da anotação"
                            className="max-h-52 w-auto object-cover"
                          />
                        </button>
                      </div>
                    )}
                    {note.audio_url && (
                      <div className="pl-5">
                        <DiaryAudioPlayer src={note.audio_url} compact />
                      </div>
                    )}
                    {(() => {
                      const likes = optimisticLikes[note.id] ?? note.likes ?? [];
                      const likedByMe = likes.includes(userRole);
                      return (
                        <div className="pl-5 mt-2.5 flex items-center gap-2">
                          <button
                            type="button"
                            onClick={() => handleToggleLike(note)}
                            className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[11px] font-mono transition-all border ${
                              likedByMe
                                ? 'bg-rose-500/15 border-rose-400/50 text-rose-300'
                                : 'bg-white/[0.03] border-white/10 text-[#94A3B8] hover:border-rose-400/35 hover:text-rose-300'
                            }`}
                            title={likedByMe ? 'Remover curtida' : 'Curtir anotação'}
                          >
                            <Heart
                              className={`w-3 h-3 transition-transform ${
                                likedByMe ? 'fill-rose-400 text-rose-400 scale-110' : ''
                              }`}
                            />
                            <span>{likes.length > 0 ? likes.length : 'Curtir'}</span>
                            {likes.length > 0 && (
                              <span className="text-[10px] opacity-85">
                                {likes.map((r) => (r === 'owner' ? '✨' : '🌙')).join('')}
                              </span>
                            )}
                          </button>
                          <button
                            type="button"
                            onClick={() => startReply(note)}
                            className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[11px] font-mono text-[#94A3B8] bg-white/[0.03] border border-white/10 hover:border-[#E2BC6B]/40 hover:text-[#E2BC6B] transition-all"
                            title="Responder a esta anotação"
                          >
                            <CornerUpLeft className="w-3 h-3" />
                            <span>Responder</span>
                          </button>
                        </div>
                      );
                    })()}
                  </>
                )}
              </div>
            );
          })}
        </div>
      )}
      {lightboxUrl && (
        <PhotoLightbox
          isOpen={!!lightboxUrl}
          imageUrl={lightboxUrl}
          onClose={() => setLightboxUrl(null)}
        />
      )}
      {transferNoteId && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
          <div
            onClick={() => !transferring && setTransferNoteId(null)}
            className="fixed inset-0 bg-black/75 backdrop-blur-xs"
          />
          <div className="relative z-10 w-full max-w-md max-h-[80vh] flex flex-col rounded-2xl bg-[#0B142A] border border-[#E2BC6B]/35 p-5 shadow-2xl">
            <div className="flex items-center justify-between pb-3 mb-3 border-b border-[#E2BC6B]/15">
              <div className="flex items-center gap-2">
                <ArrowRightLeft className="w-4 h-4 text-[#A5C8FF]" />
                <h4 className="font-serif text-base text-[#F2ECE1]">
                  Transferir anotação para qual carta?
                </h4>
              </div>
              <button
                type="button"
                disabled={transferring}
                onClick={() => setTransferNoteId(null)}
                className="text-xs font-mono text-[#94A3B8] hover:text-[#F2ECE1] p-1"
              >
                ✕
              </button>
            </div>
            <div className="overflow-y-auto space-y-2 pr-1">
              {allEntries
                .map((e, idx) => ({ entry: e, pageNumber: idx + 1 }))
                .filter(({ entry }) => entry.id !== entryId)
                .map(({ entry, pageNumber }) => {
                  const isOwner = entry.author_role === 'owner';
                  return (
                    <button
                      key={entry.id}
                      type="button"
                      disabled={transferring}
                      onClick={() => handleTransferNote(entry.id)}
                      className="w-full text-left p-3 rounded-xl bg-[#070D1E]/80 hover:bg-[#122044] border border-[#1E2E52] hover:border-[#E2BC6B]/45 transition-all flex items-center justify-between gap-2 disabled:opacity-50"
                    >
                      <div className="min-w-0">
                        <div className={`text-[10.5px] font-mono ${isOwner ? 'text-[#E2BC6B]' : 'text-[#A5C8FF]'}`}>
                          {isOwner ? '✨' : '🌙'} PÁGINA {pageNumber} • {entry.publish_date}
                        </div>
                        <div className="font-serif text-sm text-[#F2ECE1] truncate mt-0.5">
                          {entry.title || 'Sem título'}
                        </div>
                      </div>
                      <span className="text-xs font-serif text-[#A5C8FF] shrink-0">
                        {transferring ? '...' : 'Mover →'}
                      </span>
                    </button>
                  );
                })}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

