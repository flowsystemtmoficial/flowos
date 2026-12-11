'use client';

import React, { useState } from 'react';
import {
  Plus,
  Eye,
  Heart,
  Clock,
  Edit3,
  Trash2,
  CheckCircle2,
  FileText,
  Sparkles,
  Image as ImageIcon,
  Upload,
  Link as LinkIcon,
  Moon,
  Printer,
  Download,
} from 'lucide-react';
import { Entry, getTodayFortaleza, DIARY_MOODS } from '@/lib/diary-types';
import { CamouflageLock } from './CamouflageLock';
import { DiaryAudioRecorder } from './DiaryAudioControls';
import { DiaryMultiPhotoUploader, DiaryVideoLinksInput } from './DiaryMediaControls';
import { StarrySkyBackground } from './StarrySkyBackground';
import { BookPrintModal } from './BookPrintModal';
import { DiaryNotificationsBell } from './DiaryNotificationsBell';

interface AuthorStudioProps {
  entries: Entry[];
  onRefresh: () => Promise<void>;
  onLock: () => void;
  onPreview: (entryId?: string) => void;
}

export function AuthorStudio({
  entries,
  onRefresh,
  onLock,
  onPreview,
}: AuthorStudioProps) {
  const [isCreating, setIsCreating] = useState(false);
  const [editingId, setEditingId] = useState<string | null>(null);

  // Campos do formulário
  const [title, setTitle] = useState('');
  const [content, setContent] = useState('');
  const [imageUrls, setImageUrls] = useState<string[]>([]);
  const [videoLinks, setVideoLinks] = useState<string[]>([]);
  const [audioUrl, setAudioUrl] = useState('');
  const [mood, setMood] = useState('');
  const [urlInput, setUrlInput] = useState('');
  const [uploadingImage, setUploadingImage] = useState(false);
  const [publishDate, setPublishDate] = useState(getTodayFortaleza());
  const [status, setStatus] = useState<'draft' | 'published'>('published');

  const [saving, setSaving] = useState(false);
  const [deletingId, setDeletingId] = useState<string | null>(null);
  const [printModalOpen, setPrintModalOpen] = useState(false);
  const [exportMenuOpen, setExportMenuOpen] = useState(false);

  const handleExportAll = (format: 'markdown' | 'json') => {
    setExportMenuOpen(false);
    if (entries.length === 0) return;
    const sorted = [...entries].sort((a, b) => {
      const d = a.publish_date.localeCompare(b.publish_date);
      return d !== 0 ? d : a.created_at.localeCompare(b.created_at);
    });
    const today = getTodayFortaleza();

    let contentStr = '';
    let mime = 'text/plain;charset=utf-8';
    let filename = `caderno-de-notas-${today}.md`;

    if (format === 'json') {
      contentStr = JSON.stringify(
        {
          exported_at: new Date().toISOString(),
          total: sorted.length,
          entries: sorted,
        },
        null,
        2
      );
      mime = 'application/json;charset=utf-8';
      filename = `caderno-de-notas-backup-${today}.json`;
    } else {
      const lines: string[] = [
        '# Caderno de Notas — Exportação Completa',
        `Exportado em: ${today} · Total de cartas: ${sorted.length}`,
        '',
      ];
      sorted.forEach((e, idx) => {
        const author = e.author_role === 'partner' ? '🌙 Lua' : '✨ Estrela';
        const titleTxt = e.title?.trim() || `Carta #${idx + 1}`;
        lines.push('---');
        lines.push(`## ${idx + 1}. ${titleTxt}`);
        lines.push(`- **Data:** ${e.publish_date} | **Autor:** ${author} | **Status:** ${e.status}`);
        if (e.mood) lines.push(`- **Clima:** ${e.mood}`);
        if (e.liked) lines.push(`- **Curtida:** ❤️ Sim`);
        if (e.reaction) lines.push(`- **Reação:** ${e.reaction}`);
        if (e.read_at) lines.push(`- **Lida em:** ${e.read_at}`);
        lines.push('');
        if (e.content?.trim()) {
          lines.push(e.content.trim());
          lines.push('');
        }
        const imgs = e.image_urls?.length ? e.image_urls : e.image_url ? [e.image_url] : [];
        if (imgs.length) {
          lines.push('**Fotos:**');
          imgs.forEach((u) => lines.push(`- ${u}`));
          lines.push('');
        }
        if (e.audio_url) {
          lines.push(`**Áudio:** ${e.audio_url}`);
          lines.push('');
        }
        if (e.video_links?.length) {
          lines.push('**Vídeos:**');
          e.video_links.forEach((u) => lines.push(`- ${u}`));
          lines.push('');
        }
        if (e.notes?.length) {
          lines.push(`**Anotações à Margem (${e.notes.length}):**`);
          e.notes.forEach((n) => {
            const nAuthor = n.author_role === 'partner' ? '🌙 Lua' : '✨ Estrela';
            lines.push(`- [${n.created_at}] **${nAuthor}:** ${n.content || ''}${n.audio_url ? ` (Áudio: ${n.audio_url})` : ''}${n.image_url ? ` (Foto: ${n.image_url})` : ''}`);
          });
          lines.push('');
        }
      });
      contentStr = lines.join('\n');
    }

    const blob = new Blob([contentStr], { type: mime });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  };

  const resetForm = () => {
    setTitle('');
    setContent('');
    setImageUrls([]);
    setVideoLinks([]);
    setAudioUrl('');
    setMood('');
    setUrlInput('');
    setPublishDate(getTodayFortaleza());
    setStatus('published');
    setEditingId(null);
    setIsCreating(false);
  };

  const handleEditClick = (entry: Entry) => {
    if (entry.author_role === 'partner') return; // Owner não edita cartas da parceira
    setEditingId(entry.id);
    setTitle(entry.title || '');
    setContent(entry.content);
    setImageUrls(
      entry.image_urls && entry.image_urls.length > 0
        ? entry.image_urls
        : entry.image_url
          ? [entry.image_url]
          : []
    );
    setVideoLinks(entry.video_links || []);
    setAudioUrl(entry.audio_url || '');
    setMood(entry.mood || '');
    setUrlInput('');
    setPublishDate(entry.publish_date);
    setStatus(entry.status);
    setIsCreating(true);
    window.scrollTo({ top: 0, behavior: 'smooth' });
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
          setImageUrls((prev) => [...prev, data.url]);
          return;
        }
      }

      // Fallback local via canvas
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
            const compressedDataUrl = canvas.toDataURL('image/jpeg', 0.85);
            setImageUrls((prev) => [...prev, compressedDataUrl]);
          }
        };
        img.src = event.target?.result as string;
      };
      reader.readAsDataURL(file);
    } catch (err) {
      console.error('Erro no upload da imagem:', err);
      alert('Não foi possível enviar a imagem. Tente novamente.');
    } finally {
      setUploadingImage(false);
      e.target.value = '';
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if ((!content.trim() && !audioUrl.trim() && videoLinks.length === 0) || saving) return;

    setSaving(true);
    try {
      if (editingId) {
        // Atualizar
        const res = await fetch(`/api/diary/entries/${editingId}`, {
          method: 'PUT',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            title: title.trim() || null,
            content: content.trim(),
            image_url: imageUrls[0] || null,
            image_urls: imageUrls,
            video_links: videoLinks,
            audio_url: audioUrl.trim() || null,
            mood: mood || null,
            publish_date: publishDate,
            status,
          }),
        });
        if (!res.ok) {
          const errData = await res.json().catch(() => ({}));
          throw new Error(errData.error || 'Falha ao atualizar');
        }
      } else {
        // Criar (servidor garante author_role = 'owner')
        const res = await fetch('/api/diary/entries', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            title: title.trim() || null,
            content: content.trim(),
            image_url: imageUrls[0] || null,
            image_urls: imageUrls,
            video_links: videoLinks,
            audio_url: audioUrl.trim() || null,
            mood: mood || null,
            publish_date: publishDate,
            status,
          }),
        });
        if (!res.ok) {
          const errData = await res.json().catch(() => ({}));
          throw new Error(errData.error || 'Falha ao criar');
        }
      }

      await onRefresh();
      resetForm();
    } catch (err) {
      alert(err instanceof Error ? err.message : 'Erro ao salvar a carta. Tente novamente.');
      console.error(err);
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async (id: string, entryRole: string) => {
    if (entryRole === 'partner') {
      alert('Você só pode excluir as cartas escritas por você.');
      return;
    }
    if (!confirm('Deseja realmente apagar esta página do caderno?')) return;
    setDeletingId(id);
    try {
      const res = await fetch(`/api/diary/entries/${id}`, { method: 'DELETE' });
      if (!res.ok) throw new Error('Falha ao excluir');
      await onRefresh();
    } catch (err) {
      alert('Erro ao excluir página.');
      console.error(err);
    } finally {
      setDeletingId(null);
    }
  };

  const todayStr = getTodayFortaleza();

  // Cartas não lidas enviadas pela parceira
  const unreadPartnerEntries = entries.filter(
    (e) => e.author_role === 'partner' && !e.read_at && e.status === 'published'
  );

  const getEntryBadge = (entry: Entry) => {
    const isPartner = entry.author_role === 'partner';

    if (entry.status === 'draft') {
      return (
        <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-mono bg-[#1E2E52]/60 text-[#94A3B8] border border-[#1E2E52]">
          <FileText className="w-3 h-3" />
          Rascunho
        </span>
      );
    }
    if (entry.publish_date > todayStr) {
      return (
        <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-mono bg-amber-950/40 text-amber-300 border border-amber-800/40">
          <Clock className="w-3 h-3 text-amber-300" />
          Agendada para {entry.publish_date.split('-').reverse().slice(0, 2).join('/')}
        </span>
      );
    }
    return (
      <span
        className={`inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-[11px] font-mono border ${
          isPartner
            ? 'bg-[#A5C8FF]/15 text-[#A5C8FF] border-[#A5C8FF]/30'
            : 'bg-emerald-950/40 text-emerald-300 border border-emerald-800/40'
        }`}
      >
        <CheckCircle2 className={`w-3 h-3 ${isPartner ? 'text-[#A5C8FF]' : 'text-emerald-400'}`} />
        Publicada
      </span>
    );
  };

  return (
    <div className="min-h-screen w-full bg-[#050A18] text-[#F2ECE1] selection:bg-[#E2BC6B]/25 pb-20 relative overflow-x-hidden">
      {/* Céu Estrelado Fixo de Fundo */}
      <StarrySkyBackground />

      <CamouflageLock onLock={onLock} />

      {/* Header do Estúdio */}
      <header className="sticky top-0 z-30 bg-[#0B142A]/85 backdrop-blur-md border-b border-[#E2BC6B]/20 px-5 py-3.5">
        <div className="max-w-xl mx-auto flex items-center justify-between">
          <div>
            <h1 className="font-serif text-lg font-medium text-[#F2ECE1]">
              Estúdio do Caderno
            </h1>
            <p className="text-[11px] font-mono text-[#E2BC6B]/80">
              Área do Autor
            </p>
          </div>

          <div className="flex items-center gap-2 pr-12">
            <DiaryNotificationsBell
              entries={entries}
              viewerRole="owner"
              onRefresh={onRefresh}
              onSelectEntry={(entryId) => onPreview(entryId)}
            />

            <div className="relative">
              <button
                type="button"
                onClick={() => setExportMenuOpen((v) => !v)}
                disabled={entries.length === 0}
                className="flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-[#E2BC6B]/40 bg-[#122044] hover:bg-[#1A2E5E] text-xs font-serif italic text-[#E2BC6B] hover:text-[#F8E7B9] disabled:opacity-40 transition-all shadow-xs"
                title="Exportar todas as cartas (somente Autor)"
              >
                <Download className="w-3.5 h-3.5" />
                <span className="hidden sm:inline">Exportar</span>
              </button>

              {exportMenuOpen && (
                <div className="absolute right-0 mt-2 w-52 rounded-xl bg-[#0B142A]/98 backdrop-blur-xl border border-[#E2BC6B]/30 shadow-2xl z-50 overflow-hidden py-1">
                  <button
                    type="button"
                    onClick={() => handleExportAll('markdown')}
                    className="w-full text-left px-3.5 py-2 text-xs font-serif text-[#F2ECE1] hover:bg-[#122044] flex items-center justify-between"
                  >
                    <span>Exportar Texto (.md)</span>
                    <span className="text-[10px] font-mono text-[#E2BC6B]">Legível</span>
                  </button>
                  <button
                    type="button"
                    onClick={() => handleExportAll('json')}
                    className="w-full text-left px-3.5 py-2 text-xs font-serif text-[#F2ECE1] hover:bg-[#122044] flex items-center justify-between"
                  >
                    <span>Exportar Backup (.json)</span>
                    <span className="text-[10px] font-mono text-[#A5C8FF]">Completo</span>
                  </button>
                </div>
              )}
            </div>

            <button
              onClick={() => setPrintModalOpen(true)}
              className="flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-[#E2BC6B]/40 bg-[#122044] hover:bg-[#1A2E5E] text-xs font-serif italic text-[#E2BC6B] hover:text-[#F8E7B9] transition-all shadow-xs"
              title="Diagramar e Imprimir Livro"
            >
              <Printer className="w-3.5 h-3.5" />
              <span>Imprimir Livro</span>
            </button>

            <button
              onClick={() => onPreview()}
              className="flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-[#E2BC6B]/40 bg-[#122044] hover:bg-[#1A2E5E] text-xs font-serif italic text-[#E2BC6B] hover:text-[#F8E7B9] transition-all shadow-xs"
            >
              <Eye className="w-3.5 h-3.5" />
              <span>Ver no Diário</span>
            </button>
          </div>
        </div>
      </header>

      <main className="max-w-xl mx-auto px-4 sm:px-5 pt-6 space-y-6 relative z-10">
        {/* Banner discreto se houver carta nova da parceira */}
        {unreadPartnerEntries.length > 0 && (
          <div className="p-4 rounded-2xl bg-[#0B142A]/90 border border-[#A5C8FF]/40 shadow-[0_8px_30px_rgba(20,40,90,0.4)] flex items-center justify-between gap-3 animate-in fade-in">
            <div className="flex items-center gap-2.5">
              <span className="text-xl">🌙</span>
              <div>
                <p className="text-xs font-serif text-[#F2ECE1] font-medium">
                  {unreadPartnerEntries.length === 1
                    ? 'Uma nova carta da Lua chegou para você'
                    : `${unreadPartnerEntries.length} novas cartas da Lua para você ler`}
                </p>
                <p className="text-[11px] font-serif italic text-[#A5C8FF]">
                  Abra o diário para ler com calma.
                </p>
              </div>
            </div>
            <button
              onClick={() => onPreview(unreadPartnerEntries[0]?.id)}
              className="px-3 py-1.5 rounded-xl bg-[#122044] text-[#A5C8FF] border border-[#A5C8FF]/40 text-xs font-serif hover:bg-[#1A2E5E] transition-all shrink-0"
            >
              Ler agora
            </button>
          </div>
        )}

        {/* Botão de Nova Carta (se formulário fechado) */}
        {!isCreating && (
          <button
            onClick={() => {
              resetForm();
              setIsCreating(true);
            }}
            className="w-full py-4 px-5 rounded-2xl bg-gradient-to-r from-[#122044] to-[#1A2E5E] text-[#F8E7B9] border border-[#E2BC6B]/40 hover:border-[#E2BC6B] hover:shadow-[0_0_20px_rgba(226,188,107,0.2)] transition-all flex items-center justify-center gap-2.5 shadow-lg active:scale-[0.99] font-serif text-base"
          >
            <Plus className="w-5 h-5 text-[#E2BC6B]" />
            <span>Escrever Nova Página ✨</span>
          </button>
        )}

        {/* Formulário de Escrita Rápida */}
        {isCreating && (
          <section className="bg-[#0B142A]/86 backdrop-blur-md border border-[#E2BC6B]/25 rounded-2xl p-5 sm:p-6 shadow-[0_16px_50px_rgba(0,0,0,0.6)] animate-fade-in">
            <div className="flex items-center justify-between mb-4 pb-2 border-b border-[#E2BC6B]/15">
              <h2 className="font-serif text-base font-medium flex items-center gap-2 text-[#F2ECE1]">
                <Sparkles className="w-4 h-4 text-[#E2BC6B]" />
                {editingId ? 'Editar Carta' : 'Nova Carta para o Caderno'}
              </h2>
              <button
                type="button"
                onClick={resetForm}
                className="text-xs font-mono text-[#94A3B8] hover:text-[#F2ECE1]"
              >
                Cancelar
              </button>
            </div>

            <form onSubmit={handleSubmit} className="space-y-4">
              {/* Data de Publicação e Status */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div>
                  <label className="block text-[11px] font-mono uppercase tracking-wider text-[#E2BC6B]/80 mb-1">
                    Data de Liberação
                  </label>
                  <div className="relative">
                    <input
                      type="date"
                      value={publishDate}
                      onChange={(e) => setPublishDate(e.target.value)}
                      required
                      className="w-full px-3 py-2 rounded-xl bg-[#070D1E]/90 border border-[#1E2E52] text-sm text-[#F2ECE1] focus:outline-hidden focus:border-[#E2BC6B]"
                    />
                    <div className="flex items-center gap-1.5 mt-1.5">
                      <button
                        type="button"
                        onClick={() => setPublishDate(todayStr)}
                        className={`px-2.5 py-1 rounded-lg text-[11px] font-mono border transition-colors ${
                          publishDate === todayStr
                            ? 'bg-[#E2BC6B]/20 text-[#E2BC6B] border-[#E2BC6B]/50 font-medium shadow-2xs'
                            : 'bg-[#070D1E] text-[#94A3B8] border-[#1E2E52] hover:border-[#E2BC6B]/40'
                        }`}
                      >
                        Hoje ({todayStr.split('-').reverse().slice(0, 2).join('/')})
                      </button>
                      <button
                        type="button"
                        onClick={() => {
                          const d = new Date();
                          d.setDate(d.getDate() + 1);
                          const y = d.getFullYear();
                          const m = String(d.getMonth() + 1).padStart(2, '0');
                          const day = String(d.getDate()).padStart(2, '0');
                          setPublishDate(`${y}-${m}-${day}`);
                        }}
                        className={`px-2.5 py-1 rounded-lg text-[11px] font-mono border transition-colors ${
                          publishDate > todayStr
                            ? 'bg-amber-950/40 text-amber-300 border-amber-700/50 font-medium shadow-2xs'
                            : 'bg-[#070D1E] text-[#94A3B8] border-[#1E2E52] hover:border-[#E2BC6B]/40'
                        }`}
                      >
                        Amanhã
                      </button>
                    </div>
                  </div>
                </div>

                <div>
                  <label className="block text-[11px] font-mono uppercase tracking-wider text-[#E2BC6B]/80 mb-1">
                    Status
                  </label>
                  <div className="flex rounded-xl bg-[#070D1E] p-1 border border-[#1E2E52]">
                    <button
                      type="button"
                      onClick={() => setStatus('published')}
                      className={`flex-1 py-1.5 text-xs font-serif rounded-lg transition-all ${
                        status === 'published'
                          ? 'bg-[#122044] text-[#E2BC6B] border border-[#E2BC6B]/30 shadow-2xs font-medium'
                          : 'text-[#94A3B8]'
                      }`}
                    >
                      Publicar
                    </button>
                    <button
                      type="button"
                      onClick={() => setStatus('draft')}
                      className={`flex-1 py-1.5 text-xs font-serif rounded-lg transition-all ${
                        status === 'draft'
                          ? 'bg-[#122044] text-[#E2BC6B] border border-[#E2BC6B]/30 shadow-2xs font-medium'
                          : 'text-[#94A3B8]'
                      }`}
                    >
                      Rascunho
                    </button>
                  </div>
                </div>
              </div>

              {/* Título opcional */}
              <div>
                <label className="block text-[11px] font-mono uppercase tracking-wider text-[#E2BC6B]/80 mb-1">
                  Título da Carta <span className="opacity-50">(opcional)</span>
                </label>
                <input
                  type="text"
                  value={title}
                  onChange={(e) => setTitle(e.target.value)}
                  placeholder="Ex: Sobre as estrelas de hoje..."
                  className="w-full px-3.5 py-2.5 rounded-xl bg-[#070D1E]/90 border border-[#1E2E52] text-sm font-serif placeholder-[#64748B] text-[#F2ECE1] focus:outline-hidden focus:border-[#E2BC6B]"
                />
              </div>

              {/* Múltiplas Fotografias / Memórias */}
              <DiaryMultiPhotoUploader imageUrls={imageUrls} onChange={setImageUrls} accent="gold" />

              {/* Links de Vídeos (TikTok, Instagram, YouTube) */}
              <DiaryVideoLinksInput videoLinks={videoLinks} onChange={setVideoLinks} accent="gold" />

              {/* Humor da Página */}
              <div>
                <label className="block text-[11px] font-mono uppercase tracking-wider text-[#E2BC6B]/80 mb-2">
                  Humor da Página (Opcional)
                </label>
                <div className="flex flex-wrap gap-2">
                  {DIARY_MOODS.map((m) => {
                    const active = mood === m.id;
                    return (
                      <button
                        key={m.id}
                        type="button"
                        onClick={() => setMood(active ? '' : m.id)}
                        className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-xs font-serif border transition-all ${
                          active
                            ? 'bg-[#E2BC6B]/20 text-[#E2BC6B] border-[#E2BC6B]'
                            : 'bg-[#070D1E]/70 text-[#94A3B8] border-[#1E2E52] hover:border-[#E2BC6B]/40'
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
              <DiaryAudioRecorder audioUrl={audioUrl} onChange={setAudioUrl} />

              {/* Conteúdo da carta */}
              <div>
                <label className="block text-[11px] font-mono uppercase tracking-wider text-[#E2BC6B]/80 mb-1">
                  O que o coração quer dizer?
                </label>
                <textarea
                  rows={8}
                  value={content}
                  onChange={(e) => setContent(e.target.value)}
                  placeholder="Escreva aqui com calma. As quebras de linha e parágrafos serão preservados como folhas de livro..."
                  className="w-full p-4 rounded-xl bg-[#070D1E]/90 border border-[#1E2E52] text-base font-serif leading-relaxed placeholder-[#64748B] text-[#F2ECE1] focus:outline-hidden focus:border-[#E2BC6B] resize-y"
                />
              </div>

              {/* Botões do Formulário */}
              <div className="flex items-center gap-3 pt-2">
                <button
                  type="submit"
                  disabled={saving || !content.trim()}
                  className="flex-1 py-3 px-4 rounded-xl bg-gradient-to-r from-[#122044] to-[#1A2E5E] text-[#F8E7B9] border border-[#E2BC6B]/40 hover:border-[#E2BC6B] disabled:opacity-50 transition-all font-serif text-sm flex items-center justify-center gap-2 shadow-xs"
                >
                  {saving ? (
                    <div className="w-4 h-4 border-2 border-[#E2BC6B] border-t-transparent rounded-full animate-spin" />
                  ) : editingId ? (
                    'Atualizar Página'
                  ) : (
                    'Guardar no Caderno ✨'
                  )}
                </button>
                <button
                  type="button"
                  onClick={resetForm}
                  className="py-3 px-4 rounded-xl border border-[#1E2E52] text-xs font-mono text-[#94A3B8] hover:text-[#F2ECE1] hover:bg-[#122044]"
                >
                  Cancelar
                </button>
              </div>
            </form>
          </section>
        )}

        {/* Lista de Páginas do Caderno */}
        <section className="space-y-3">
          <div className="flex items-center justify-between pb-1">
            <h2 className="font-serif text-sm tracking-wider uppercase text-[#E2BC6B]/85">
              Todas as Páginas ({entries.length})
            </h2>
            <span className="text-[11px] font-mono text-[#94A3B8]">
              Hoje: {todayStr}
            </span>
          </div>

          {entries.length === 0 ? (
            <div className="text-center py-12 bg-[#0B142A]/86 backdrop-blur-md rounded-2xl border border-dashed border-[#1E2E52] p-6">
              <FileText className="w-8 h-8 opacity-30 mx-auto mb-2 text-[#E2BC6B]" />
              <p className="font-serif text-base text-[#F2ECE1]">
                Nenhuma página escrita ainda.
              </p>
              <p className="text-xs text-[#94A3B8] mt-1 font-serif italic">
                Comece escrevendo a primeira carta acima.
              </p>
            </div>
          ) : (
            <div className="space-y-3">
              {entries.map((entry) => {
                const isPartner = entry.author_role === 'partner';

                return (
                  <div
                    key={entry.id}
                    className={`p-4 sm:p-5 rounded-2xl bg-[#0B142A]/86 backdrop-blur-md transition-all flex flex-col justify-between gap-3 shadow-[0_8px_30px_rgba(0,0,0,0.4)] border ${
                      isPartner
                        ? 'border-[#A5C8FF]/35 hover:border-[#A5C8FF]/60'
                        : 'border-[#1E2E52] hover:border-[#E2BC6B]/40'
                    }`}
                  >
                    <div>
                      <div className="flex items-center justify-between gap-2 mb-2">
                        <div className="flex items-center gap-2 flex-wrap">
                          {/* Selo poético Estrela / Lua */}
                          <span
                            className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-mono border ${
                              isPartner
                                ? 'bg-[#A5C8FF]/10 text-[#A5C8FF] border-[#A5C8FF]/35'
                                : 'bg-[#E2BC6B]/10 text-[#E2BC6B] border-[#E2BC6B]/30'
                            }`}
                          >
                            <span>{isPartner ? '🌙' : '✨'}</span>
                            <span>{isPartner ? 'Carta da Lua' : 'Sua carta'}</span>
                          </span>

                          {getEntryBadge(entry)}

                          {entry.image_url && (
                            <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-mono bg-indigo-950/40 text-indigo-300 border border-indigo-800/40">
                              <ImageIcon className="w-3 h-3" />
                              Foto
                            </span>
                          )}
                          {entry.audio_url && (
                            <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-mono bg-amber-950/40 text-[#E2BC6B] border border-[#E2BC6B]/30">
                              🎙️ Áudio
                            </span>
                          )}
                          {entry.mood && (() => {
                            const m = DIARY_MOODS.find((x) => x.id === entry.mood);
                            return m ? (
                              <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-serif bg-white/5 text-[#F2ECE1] border border-white/10">
                                {m.emoji} {m.label}
                              </span>
                            ) : null;
                          })()}
                          {entry.reaction && (
                            <span className="inline-flex items-center px-2 py-0.5 rounded-full text-[11px] bg-[#E2BC6B]/10 border border-[#E2BC6B]/30">
                              {entry.reaction}
                            </span>
                          )}

                          <span className="text-xs font-mono text-[#94A3B8]">
                            {entry.publish_date}
                          </span>
                        </div>

                        {/* Indicadores de Leitura e Curtida */}
                        <div className="flex items-center gap-2 text-xs">
                          {entry.liked && (
                            <span
                              title="Guardado no coração"
                              className="flex items-center gap-1 text-[#E2BC6B] font-serif italic"
                            >
                              <Heart className="w-3.5 h-3.5 fill-[#E2BC6B]" />
                              <span className="hidden sm:inline">Curtiu</span>
                            </span>
                          )}
                          {entry.read_at ? (
                            <span
                              title={`Lida em ${new Date(entry.read_at).toLocaleString('pt-BR')}`}
                              className="flex items-center gap-1 text-emerald-400 font-mono text-[11px]"
                            >
                              <CheckCircle2 className="w-3.5 h-3.5" />
                              <span className="hidden sm:inline">Lida</span>
                            </span>
                          ) : (
                            <span
                              title="Ainda não foi aberta"
                              className="text-[#94A3B8]/60 font-mono text-[11px]"
                            >
                              Não lida
                            </span>
                          )}
                        </div>
                      </div>

                      <div className="flex items-start gap-3">
                        <div className="flex-1 min-w-0">
                          {entry.title && (
                            <h3
                              className={`font-serif text-base font-medium mb-1 ${
                                isPartner ? 'text-[#A5C8FF]' : 'text-[#E2BC6B]'
                              }`}
                            >
                              {entry.title}
                            </h3>
                          )}

                          <p className="font-serif text-sm text-[#F2ECE1]/85 line-clamp-3 leading-relaxed">
                            {entry.content}
                          </p>
                        </div>

                        {entry.image_url && (
                          <div className="shrink-0 w-16 h-16 rounded-xl overflow-hidden border border-[#1E2E52] bg-black/40 shadow-xs">
                            {/* eslint-disable-next-line @next/next/no-img-element */}
                            <img
                              src={entry.image_url}
                              alt=""
                              className="w-full h-full object-cover"
                            />
                          </div>
                        )}
                      </div>
                    </div>

                    {/* Ações da carta */}
                    <div className="pt-2 border-t border-[#1E2E52]/60 flex items-center justify-between gap-2">
                      <button
                        type="button"
                        onClick={() => onPreview(entry.id)}
                        className="inline-flex items-center gap-1 text-[11px] font-mono text-[#94A3B8] hover:text-[#E2BC6B] transition-colors"
                        title={`Abrir rota /cadernodenotas/${entry.id}`}
                      >
                        <LinkIcon className="w-3 h-3" />
                        <span>/cadernodenotas/{entry.id.slice(0, 12)}…</span>
                      </button>

                      <div className="flex items-center gap-2">
                        {isPartner ? (
                          <button
                            onClick={() => onPreview(entry.id)}
                            className="px-3 py-1.5 rounded-lg text-xs font-serif italic text-[#A5C8FF] hover:bg-[#122044] transition-colors"
                          >
                            Ler no diário 🌙
                          </button>
                        ) : (
                          <>
                            <button
                              onClick={() => handleEditClick(entry)}
                              className="p-2 rounded-lg text-[#94A3B8] hover:text-[#E2BC6B] hover:bg-[#122044] transition-colors"
                              title="Editar carta"
                            >
                              <Edit3 className="w-4 h-4" />
                            </button>
                            <button
                              onClick={() => handleDelete(entry.id, entry.author_role)}
                              disabled={deletingId === entry.id}
                              className="p-2 rounded-lg text-rose-400/80 hover:text-rose-400 hover:bg-rose-950/30 transition-colors"
                              title="Excluir carta"
                            >
                              <Trash2 className="w-4 h-4" />
                            </button>
                          </>
                        )}
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </section>
      </main>

      {/* Modal de Diagramação e Impressão para Livro Físico */}
      <BookPrintModal
        entries={entries}
        isOpen={printModalOpen}
        onClose={() => setPrintModalOpen(false)}
      />
    </div>
  );
}
