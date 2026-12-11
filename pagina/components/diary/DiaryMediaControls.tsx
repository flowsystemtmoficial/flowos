'use client';

import React, { useState } from 'react';
import {
  Image as ImageIcon,
  Link as LinkIcon,
  Plus,
  Trash2,
  Upload,
  Video,
  ExternalLink,
  X,
} from 'lucide-react';

export function detectVideoPlatform(url: string): {
  label: string;
  emoji: string;
  colorClass: string;
  youtubeEmbedUrl?: string;
  isDirectVideo?: boolean;
} {
  const lower = url.toLowerCase();
  if (
    /\.(mp4|mov|webm|m4v|ogg)(\?|$)/i.test(lower) ||
    (lower.includes('/uploads/') &&
      !lower.includes('tiktok.com') &&
      !lower.includes('instagram.com') &&
      !lower.includes('youtube.com'))
  ) {
    return {
      label: 'Vídeo Enviado',
      emoji: '🎥',
      colorClass: 'bg-emerald-950/40 text-emerald-300 border-emerald-500/30',
      isDirectVideo: true,
    };
  }
  if (lower.includes('tiktok.com')) {
    return {
      label: 'TikTok',
      emoji: '🎵',
      colorClass: 'bg-pink-950/40 text-pink-300 border-pink-500/30',
    };
  }
  if (lower.includes('instagram.com')) {
    return {
      label: lower.includes('/reel') ? 'Instagram Reels' : 'Instagram',
      emoji: '📸',
      colorClass: 'bg-fuchsia-950/40 text-fuchsia-300 border-fuchsia-500/30',
    };
  }
  if (lower.includes('youtube.com') || lower.includes('youtu.be')) {
    let videoId = '';
    try {
      const u = new URL(url.startsWith('http') ? url : `https://${url}`);
      if (u.hostname.includes('youtu.be')) {
        videoId = u.pathname.replace('/', '');
      } else if (u.pathname.includes('/shorts/')) {
        videoId = u.pathname.split('/shorts/')[1]?.split('/')[0] || '';
      } else {
        videoId = u.searchParams.get('v') || '';
      }
    } catch {
      // ignora
    }
    return {
      label: lower.includes('/shorts/') ? 'YouTube Shorts' : 'YouTube',
      emoji: '▶️',
      colorClass: 'bg-rose-950/40 text-rose-300 border-rose-500/30',
      youtubeEmbedUrl: videoId ? `https://www.youtube.com/embed/${videoId}` : undefined,
    };
  }
  if (lower.includes('kwai.com')) {
    return {
      label: 'Kwai',
      emoji: '🎬',
      colorClass: 'bg-orange-950/40 text-orange-300 border-orange-500/30',
    };
  }
  return {
    label: 'Vídeo / Link',
    emoji: '🎬',
    colorClass: 'bg-[#122044] text-[#A5C8FF] border-[#A5C8FF]/30',
  };
}

interface DiaryMultiPhotoUploaderProps {
  imageUrls: string[];
  onChange: (urls: string[]) => void;
  accent?: 'gold' | 'blue';
}

export function DiaryMultiPhotoUploader({
  imageUrls,
  onChange,
  accent = 'gold',
}: DiaryMultiPhotoUploaderProps) {
  const [uploading, setUploading] = useState(false);
  const [urlInput, setUrlInput] = useState('');

  const borderAccent = accent === 'gold' ? 'border-[#E2BC6B]' : 'border-[#A5C8FF]';
  const textAccent = accent === 'gold' ? 'text-[#E2BC6B]' : 'text-[#A5C8FF]';

  const handleFilesUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const files = Array.from(e.target.files || []);
    if (files.length === 0) return;

    setUploading(true);
    const uploaded: string[] = [];
    try {
      for (const file of files) {
        const formData = new FormData();
        formData.append('file', file);
        const res = await fetch('/api/upload', { method: 'POST', body: formData });
        if (res.ok) {
          const data = await res.json();
          if (data.url) uploaded.push(data.url);
        }
      }
      if (uploaded.length > 0) {
        onChange([...imageUrls, ...uploaded]);
      } else {
        alert('Não foi possível enviar as imagens. Tente novamente.');
      }
    } catch (err) {
      console.error('Erro no upload múltiplo:', err);
      alert('Erro ao enviar fotos.');
    } finally {
      setUploading(false);
      e.target.value = '';
    }
  };

  const addUrl = () => {
    const trimmed = urlInput.trim();
    if (!trimmed) return;
    onChange([...imageUrls, trimmed]);
    setUrlInput('');
  };

  const removeAt = (idx: number) => {
    onChange(imageUrls.filter((_, i) => i !== idx));
  };

  return (
    <div className="space-y-2.5">
      <label className="text-[11px] font-serif uppercase tracking-wider text-[#94A3B8] flex items-center justify-between">
        <span className="flex items-center gap-1.5">
          <ImageIcon className={`w-3.5 h-3.5 ${textAccent}`} />
          <span>Fotografias / Memórias (Opcional · Múltiplas)</span>
        </span>
        {imageUrls.length > 0 && (
          <span className={`font-mono text-[10px] ${textAccent}`}>
            {imageUrls.length} {imageUrls.length === 1 ? 'foto' : 'fotos'}
          </span>
        )}
      </label>

      {imageUrls.length > 0 && (
        <div className="grid grid-cols-2 sm:grid-cols-3 gap-2.5">
          {imageUrls.map((url, idx) => (
            <div
              key={`${url}_${idx}`}
              className="relative group rounded-xl overflow-hidden border border-[#1E2E52] bg-[#070D1E] aspect-square"
            >
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={url} alt="" className="w-full h-full object-cover" />
              <button
                type="button"
                onClick={() => removeAt(idx)}
                title="Remover foto"
                className="absolute top-1.5 right-1.5 p-1.5 rounded-full bg-black/70 text-rose-400 hover:bg-rose-950/90 border border-white/10 transition-colors"
              >
                <X className="w-3.5 h-3.5" />
              </button>
            </div>
          ))}
        </div>
      )}

      <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2">
        <label className="flex-1 flex items-center justify-center gap-2 py-3 px-4 rounded-xl border border-dashed border-[#1E2E52] bg-[#070D1E]/70 hover:bg-[#122044]/60 cursor-pointer transition-colors text-xs font-serif text-[#94A3B8] active:scale-[0.99]">
          {uploading ? (
            <>
              <div className={`w-3.5 h-3.5 border-2 ${borderAccent} border-t-transparent rounded-full animate-spin`} />
              <span>Enviando fotos...</span>
            </>
          ) : (
            <>
              <Upload className={`w-4 h-4 ${textAccent}`} />
              <span>
                {imageUrls.length > 0
                  ? 'Adicionar mais fotos da galeria'
                  : 'Escolher fotos da galeria'}
              </span>
            </>
          )}
          <input
            type="file"
            accept="image/*"
            multiple
            disabled={uploading}
            onChange={handleFilesUpload}
            className="hidden"
          />
        </label>

        <div className="relative flex-1">
          <input
            type="url"
            value={urlInput}
            onChange={(e) => setUrlInput(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === 'Enter') {
                e.preventDefault();
                addUrl();
              }
            }}
            placeholder="Ou cole a URL da imagem..."
            className={`w-full pl-8 pr-16 py-2.5 rounded-xl bg-[#070D1E] border border-[#1E2E52] text-xs font-serif placeholder-[#64748B] text-[#F2ECE1] focus:outline-hidden focus:${borderAccent}`}
          />
          <LinkIcon className="w-3.5 h-3.5 text-[#64748B] absolute left-2.5 top-1/2 -translate-y-1/2" />
          {urlInput.trim() && (
            <button
              type="button"
              onClick={addUrl}
              className={`absolute right-1.5 top-1/2 -translate-y-1/2 px-2.5 py-1 text-[11px] font-mono bg-[#122044] ${textAccent} border border-[#E2BC6B]/30 rounded-lg hover:bg-[#1A2E5E]`}
            >
              Add
            </button>
          )}
        </div>
      </div>
    </div>
  );
}

interface DiaryVideoLinksInputProps {
  videoLinks: string[];
  onChange: (links: string[]) => void;
  accent?: 'gold' | 'blue';
}

export function DiaryVideoLinksInput({
  videoLinks,
  onChange,
  accent = 'gold',
}: DiaryVideoLinksInputProps) {
  const [input, setInput] = useState('');
  const [uploading, setUploading] = useState(false);
  const textAccent = accent === 'gold' ? 'text-[#E2BC6B]' : 'text-[#A5C8FF]';
  const borderAccent = accent === 'gold' ? 'border-[#E2BC6B]' : 'border-[#A5C8FF]';

  const handleVideoFilesUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const files = Array.from(e.target.files || []);
    if (files.length === 0) return;

    setUploading(true);
    const uploaded: string[] = [];
    try {
      for (const file of files) {
        const formData = new FormData();
        formData.append('file', file);
        const res = await fetch('/api/upload', { method: 'POST', body: formData });
        if (res.ok) {
          const data = await res.json();
          if (data.url) uploaded.push(data.url);
        }
      }
      if (uploaded.length > 0) {
        onChange([...videoLinks, ...uploaded]);
      } else {
        alert('Não foi possível enviar o vídeo. Tente um arquivo MP4/WebM menor.');
      }
    } catch (err) {
      console.error('Erro no upload de vídeo:', err);
      alert('Erro ao enviar vídeo.');
    } finally {
      setUploading(false);
      e.target.value = '';
    }
  };

  const addVideo = () => {
    let val = input.trim();
    if (!val) return;
    if (!/^https?:\/\//i.test(val)) val = `https://${val}`;
    onChange([...videoLinks, val]);
    setInput('');
  };

  return (
    <div className="space-y-2.5">
      <label className="text-[11px] font-serif uppercase tracking-wider text-[#94A3B8] flex items-center justify-between">
        <span className="flex items-center gap-1.5">
          <Video className={`w-3.5 h-3.5 ${textAccent}`} />
          <span>Vídeos · Enviar Arquivo ou Link (Opcional)</span>
        </span>
        {videoLinks.length > 0 && (
          <span className={`font-mono text-[10px] ${textAccent}`}>
            {videoLinks.length} {videoLinks.length === 1 ? 'vídeo' : 'vídeos'}
          </span>
        )}
      </label>

      {videoLinks.length > 0 && (
        <div className="space-y-2">
          {videoLinks.map((url, idx) => {
            const info = detectVideoPlatform(url);
            return (
              <div
                key={`${url}_${idx}`}
                className="flex items-center justify-between gap-2 px-3 py-2 rounded-xl bg-[#070D1E]/90 border border-[#1E2E52]"
              >
                <span className={`px-2 py-0.5 rounded-full text-[10px] font-mono border shrink-0 ${info.colorClass}`}>
                  {info.emoji} {info.label}
                </span>
                <span className="flex-1 text-xs font-mono text-[#94A3B8] truncate">{url}</span>
                <button
                  type="button"
                  onClick={() => onChange(videoLinks.filter((_, i) => i !== idx))}
                  className="p-1 text-rose-400 hover:bg-rose-950/40 rounded-lg"
                  title="Remover vídeo"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                </button>
              </div>
            );
          })}
        </div>
      )}

      <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2">
        <label
          className={`flex items-center justify-center gap-2 px-3.5 py-2.5 rounded-xl border border-dashed border-[#1E2E52] hover:${borderAccent}/60 bg-[#070D1E] cursor-pointer text-xs font-serif text-[#94A3B8] hover:text-[#F2ECE1] transition-colors shrink-0`}
        >
          {uploading ? (
            <span className="flex items-center gap-1.5 animate-pulse">
              <Upload className={`w-3.5 h-3.5 ${textAccent}`} />
              Enviando vídeo...
            </span>
          ) : (
            <>
              <Upload className={`w-3.5 h-3.5 ${textAccent}`} />
              <span>Enviar vídeo</span>
            </>
          )}
          <input
            type="file"
            accept="video/*"
            multiple
            disabled={uploading}
            onChange={handleVideoFilesUpload}
            className="hidden"
          />
        </label>

        <div className="flex items-center gap-2 flex-1">
          <div className="relative flex-1">
            <input
              type="url"
              value={input}
              onChange={(e) => setInput(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter') {
                  e.preventDefault();
                  addVideo();
                }
              }}
              placeholder="Ou cole link do TikTok, Instagram, YouTube..."
              className={`w-full pl-8 pr-3 py-2.5 rounded-xl bg-[#070D1E] border border-[#1E2E52] text-xs font-serif placeholder-[#64748B] text-[#F2ECE1] focus:outline-hidden focus:${borderAccent}`}
            />
            <Video className="w-3.5 h-3.5 text-[#64748B] absolute left-2.5 top-1/2 -translate-y-1/2" />
          </div>
          <button
            type="button"
            onClick={addVideo}
            disabled={!input.trim()}
            className={`inline-flex items-center gap-1 px-3 py-2.5 rounded-xl bg-[#122044] ${textAccent} border border-[#E2BC6B]/30 hover:bg-[#1A2E5E] text-xs font-serif disabled:opacity-40 transition-colors shrink-0`}
          >
            <Plus className="w-3.5 h-3.5" />
            <span>Adicionar</span>
          </button>
        </div>
      </div>
    </div>
  );
}

export function DiaryVideoLinksViewer({ videoLinks }: { videoLinks: string[] }) {
  if (!videoLinks || videoLinks.length === 0) return null;

  return (
    <div className="my-6 space-y-3">
      {videoLinks.map((url, idx) => {
        const info = detectVideoPlatform(url);
        return (
          <div
            key={`${url}_${idx}`}
            className="p-3.5 rounded-2xl bg-[#070D1E]/90 border border-[#E2BC6B]/25 space-y-2.5 shadow-lg"
          >
            <div className="flex items-center justify-between gap-2">
              <span className={`inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-[11px] font-mono border ${info.colorClass}`}>
                <span>{info.emoji}</span>
                <span>{info.label}</span>
              </span>
              <a
                href={url}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-xs font-serif bg-[#122044] text-[#E2BC6B] border border-[#E2BC6B]/35 hover:bg-[#1A2E62] transition-colors"
              >
                <span>Assistir vídeo</span>
                <ExternalLink className="w-3 h-3" />
              </a>
            </div>

            {info.isDirectVideo ? (
              <div className="w-full rounded-xl overflow-hidden border border-white/10 bg-black">
                <video
                  src={url}
                  controls
                  playsInline
                  preload="metadata"
                  className="w-full max-h-[420px] object-contain"
                />
              </div>
            ) : info.youtubeEmbedUrl ? (
              <div className="aspect-video w-full rounded-xl overflow-hidden border border-white/10 bg-black">
                <iframe
                  src={info.youtubeEmbedUrl}
                  title={`Vídeo ${idx + 1}`}
                  className="w-full h-full"
                  allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
                  allowFullScreen
                />
              </div>
            ) : (
              <a
                href={url}
                target="_blank"
                rel="noopener noreferrer"
                className="block text-xs font-mono text-[#94A3B8] hover:text-[#F2ECE1] truncate underline decoration-[#E2BC6B]/40 underline-offset-4"
              >
                {url}
              </a>
            )}
          </div>
        );
      })}
    </div>
  );
}
