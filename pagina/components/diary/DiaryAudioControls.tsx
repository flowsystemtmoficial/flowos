'use client';

import React, { useState, useRef, useEffect } from 'react';
import { Mic, Pause, Play, Square, Trash2, Upload, Volume2, X } from 'lucide-react';
import { ambientAudio } from './AmbientMusic';

async function convertBlobToWav(blob: Blob): Promise<Blob | null> {
  try {
    const AudioCtx =
      window.AudioContext ||
      (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    if (!AudioCtx) return null;

    const ctx = new AudioCtx();
    const arrayBuffer = await blob.arrayBuffer();
    const decoded = await ctx.decodeAudioData(arrayBuffer);
    await ctx.close().catch(() => {});

    // Downsample para 16000 Hz mono 16-bit PCM (~1.9 MB/min, 100% compatível com iOS/Android/Web)
    const targetRate = 16000;
    const offline = new OfflineAudioContext(
      1,
      Math.max(1, Math.ceil(decoded.duration * targetRate)),
      targetRate
    );
    const source = offline.createBufferSource();
    source.buffer = decoded;
    source.connect(offline.destination);
    source.start(0);
    const rendered = await offline.startRendering();
    const samples = rendered.getChannelData(0);

    const buffer = new ArrayBuffer(44 + samples.length * 2);
    const view = new DataView(buffer);
    const writeStr = (offset: number, str: string) => {
      for (let i = 0; i < str.length; i++) view.setUint8(offset + i, str.charCodeAt(i));
    };

    writeStr(0, 'RIFF');
    view.setUint32(4, 36 + samples.length * 2, true);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    view.setUint32(16, 16, true);
    view.setUint16(20, 1, true);
    view.setUint16(22, 1, true);
    view.setUint32(24, targetRate, true);
    view.setUint32(28, targetRate * 2, true);
    view.setUint16(32, 2, true);
    view.setUint16(34, 16, true);
    writeStr(36, 'data');
    view.setUint32(40, samples.length * 2, true);

    let offset = 44;
    for (let i = 0; i < samples.length; i++, offset += 2) {
      const s = Math.max(-1, Math.min(1, samples[i]));
      view.setInt16(offset, s < 0 ? s * 0x8000 : s * 0x7fff, true);
    }

    return new Blob([buffer], { type: 'audio/wav' });
  } catch (err) {
    console.warn('[DiaryAudio] Falha ao converter para WAV, usando original:', err);
    return null;
  }
}

interface DiaryAudioRecorderProps {
  audioUrl: string;
  onChange: (url: string) => void;
  compact?: boolean;
  label?: string;
}

export function DiaryAudioRecorder({
  audioUrl,
  onChange,
  compact = false,
  label = 'Mensagem de Voz',
}: DiaryAudioRecorderProps) {
  const [recording, setRecording] = useState(false);
  const [uploading, setUploading] = useState(false);
  const [seconds, setSeconds] = useState(0);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  const mediaRecorderRef = useRef<MediaRecorder | null>(null);
  const chunksRef = useRef<Blob[]>([]);
  const streamRef = useRef<MediaStream | null>(null);
  const timerRef = useRef<ReturnType<typeof setInterval> | null>(null);
  const cancelledRef = useRef(false);

  const stopTimerAndStream = () => {
    if (timerRef.current) {
      clearInterval(timerRef.current);
      timerRef.current = null;
    }
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    }
  };

  useEffect(() => {
    return () => {
      cancelledRef.current = true;
      stopTimerAndStream();
    };
  }, []);

  const uploadAudioBlob = async (blob: Blob, filename: string) => {
    setUploading(true);
    setErrorMsg(null);
    try {
      const cleanMime = (blob.type || 'audio/mp4').split(';')[0].trim() || 'audio/mp4';

      // 1. Upload direto para a VPS (sem limite de 4.5MB da Vercel)
      const directRes = await fetch('https://api.fgaos.com.br/api/convex_upload', {
        method: 'POST',
        headers: { 'Content-Type': cleanMime },
        body: blob,
      }).catch(() => null);

      if (directRes && directRes.ok) {
        const directData = await directRes.json().catch(() => ({}));
        if (directData.storageId) {
          onChange(`https://api.fgaos.com.br/uploads/${directData.storageId}`);
          return;
        }
      }

      // 2. Fallback via rota Next.js /api/upload
      const formData = new FormData();
      const file = new File([blob], filename, { type: cleanMime });
      formData.append('file', file);

      const res = await fetch('/api/upload', {
        method: 'POST',
        body: formData,
      });

      if (!res.ok) {
        const data = await res.json().catch(() => ({}));
        throw new Error(data.error || `Falha no envio do áudio (HTTP ${res.status})`);
      }

      const data = await res.json();
      if (data.url) {
        onChange(data.url);
      } else {
        throw new Error('URL do áudio não retornada');
      }
    } catch (err: any) {
      console.error('[DiaryAudio] Erro no upload:', err);
      setErrorMsg(err?.message || 'Não foi possível enviar o áudio.');
    } finally {
      setUploading(false);
    }
  };

  const startRecording = async () => {
    setErrorMsg(null);
    if (!navigator?.mediaDevices?.getUserMedia) {
      setErrorMsg('Gravação de áudio não suportada neste navegador.');
      return;
    }

    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      streamRef.current = stream;
      chunksRef.current = [];
      cancelledRef.current = false;

      const preferredTypes = [
        'audio/mp4',
        'audio/webm;codecs=opus',
        'audio/webm',
        'audio/ogg;codecs=opus',
      ];
      const mimeType = preferredTypes.find(
        (t) => typeof MediaRecorder !== 'undefined' && MediaRecorder.isTypeSupported(t)
      );

      const recorder = mimeType
        ? new MediaRecorder(stream, { mimeType })
        : new MediaRecorder(stream);

      mediaRecorderRef.current = recorder;

      recorder.ondataavailable = (ev) => {
        if (ev.data && ev.data.size > 0) {
          chunksRef.current.push(ev.data);
        }
      };

      recorder.onstop = async () => {
        stopTimerAndStream();
        setRecording(false);
        if (cancelledRef.current) {
          chunksRef.current = [];
          return;
        }
        const finalType = recorder.mimeType || 'audio/webm';
        const rawBlob = new Blob(chunksRef.current, { type: finalType });
        chunksRef.current = [];
        if (rawBlob.size > 0) {
          const isNativeIosCompatible =
            finalType.includes('mp4') ||
            finalType.includes('m4a') ||
            finalType.includes('mpeg') ||
            finalType.includes('wav');
          if (isNativeIosCompatible) {
            const ext = finalType.includes('wav')
              ? 'wav'
              : finalType.includes('mpeg')
                ? 'mp3'
                : 'm4a';
            await uploadAudioBlob(rawBlob, `nota_voz_${Date.now()}.${ext}`);
          } else {
            const wavBlob = await convertBlobToWav(rawBlob);
            if (wavBlob) {
              await uploadAudioBlob(wavBlob, `nota_voz_${Date.now()}.wav`);
            } else {
              const ext = finalType.includes('ogg') ? 'ogg' : 'webm';
              await uploadAudioBlob(rawBlob, `nota_voz_${Date.now()}.${ext}`);
            }
          }
        }
      };

      recorder.start(250);
      setSeconds(0);
      setRecording(true);
      timerRef.current = setInterval(() => {
        setSeconds((s) => s + 1);
      }, 1000);
    } catch (err: any) {
      stopTimerAndStream();
      setRecording(false);
      setErrorMsg(
        err?.name === 'NotAllowedError'
          ? 'Permissão do microfone negada. Libere o microfone no navegador.'
          : 'Não foi possível iniciar o microfone.'
      );
    }
  };

  const stopRecording = () => {
    cancelledRef.current = false;
    if (mediaRecorderRef.current && mediaRecorderRef.current.state !== 'inactive') {
      mediaRecorderRef.current.stop();
    }
  };

  const cancelRecording = () => {
    cancelledRef.current = true;
    if (mediaRecorderRef.current && mediaRecorderRef.current.state !== 'inactive') {
      mediaRecorderRef.current.stop();
    } else {
      stopTimerAndStream();
      setRecording(false);
    }
  };

  const handleFileChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    await uploadAudioBlob(file, file.name);
    e.target.value = '';
  };

  const formatDuration = (sec: number) => {
    const m = Math.floor(sec / 60)
      .toString()
      .padStart(2, '0');
    const s = (sec % 60).toString().padStart(2, '0');
    return `${m}:${s}`;
  };

  return (
    <div className={compact ? 'space-y-2' : 'space-y-2.5'}>
      {!compact && (
        <label className="text-[11px] font-serif uppercase tracking-wider text-[#94A3B8] flex items-center gap-1.5">
          <Volume2 className="w-3.5 h-3.5 text-[#E2BC6B]" />
          <span>{label} (Opcional)</span>
        </label>
      )}

      {audioUrl ? (
        <div className="flex items-center gap-2.5 p-2.5 rounded-xl bg-[#070D1E]/90 border border-[#E2BC6B]/35">
          <audio controls src={audioUrl} className="flex-1 h-9 min-w-0" />
          <button
            type="button"
            onClick={() => onChange('')}
            title="Remover áudio"
            className="p-2 rounded-lg text-rose-400 hover:bg-rose-950/40 border border-rose-500/20 transition-colors shrink-0"
          >
            <Trash2 className="w-4 h-4" />
          </button>
        </div>
      ) : recording ? (
        <div className="flex items-center justify-between gap-3 p-3 rounded-xl bg-rose-950/30 border border-rose-500/40">
          <div className="flex items-center gap-2.5">
            <span className="w-2.5 h-2.5 rounded-full bg-rose-500 animate-pulse" />
            <span className="font-mono text-xs text-rose-200 font-semibold">
              Gravando {formatDuration(seconds)}
            </span>
          </div>
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={cancelRecording}
              title="Cancelar gravação"
              className="p-1.5 rounded-lg text-[#94A3B8] hover:text-white hover:bg-white/5 transition-colors"
            >
              <X className="w-4 h-4" />
            </button>
            <button
              type="button"
              onClick={stopRecording}
              className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-serif font-semibold bg-rose-500 text-white hover:bg-rose-400 transition-colors"
            >
              <Square className="w-3 h-3 fill-current" />
              <span>Parar & Anexar</span>
            </button>
          </div>
        </div>
      ) : uploading ? (
        <div className="flex items-center justify-center gap-2 py-3 px-4 rounded-xl border border-dashed border-[#E2BC6B]/40 bg-[#070D1E]/70 text-xs font-serif text-[#E2BC6B]">
          <div className="w-3.5 h-3.5 border-2 border-[#E2BC6B] border-t-transparent rounded-full animate-spin" />
          <span>Enviando áudio...</span>
        </div>
      ) : (
        <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2">
          <button
            type="button"
            onClick={startRecording}
            className="flex-1 inline-flex items-center justify-center gap-2 py-2.5 px-4 rounded-xl border border-[#E2BC6B]/35 bg-[#122044]/70 hover:bg-[#1A2E62] text-xs font-serif text-[#F2ECE1] transition-colors active:scale-[0.99]"
          >
            <Mic className="w-4 h-4 text-[#E2BC6B]" />
            <span>Gravar Áudio</span>
          </button>

          <label className="flex-1 inline-flex items-center justify-center gap-2 py-2.5 px-4 rounded-xl border border-dashed border-[#1E2E52] bg-[#070D1E]/70 hover:bg-[#122044]/60 cursor-pointer transition-colors text-xs font-serif text-[#94A3B8]">
            <Upload className="w-3.5 h-3.5 text-[#A5C8FF]" />
            <span>Enviar arquivo de áudio</span>
            <input
              type="file"
              accept="audio/*"
              onChange={handleFileChange}
              className="hidden"
            />
          </label>
        </div>
      )}

      {errorMsg && (
        <p className="text-[11px] font-serif text-rose-400">{errorMsg}</p>
      )}
    </div>
  );
}

interface DiaryAudioPlayerProps {
  src: string;
  label?: string;
  compact?: boolean;
}

const WAVE_BARS = [
  0.35, 0.62, 0.45, 0.85, 0.55, 0.95, 0.72, 0.42,
  0.78, 0.92, 0.50, 0.68, 0.88, 0.46, 0.75, 0.60,
  0.90, 0.52, 0.70, 0.40, 0.82, 0.58, 0.65, 0.38,
];

const PLAYBACK_RATES = [1, 1.25, 1.5] as const;

export function DiaryAudioPlayer({
  src,
  label = 'Carta Falada',
  compact = false,
}: DiaryAudioPlayerProps) {
  const audioRef = useRef<HTMLAudioElement | null>(null);
  const [playing, setPlaying] = useState(false);
  const [currentTime, setCurrentTime] = useState(0);
  const [duration, setDuration] = useState(0);
  const [rateIndex, setRateIndex] = useState(0);
  const [playError, setPlayError] = useState(false);

  useEffect(() => {
    setPlaying(false);
    setCurrentTime(0);
    setDuration(0);
    setPlayError(false);
    return () => {
      ambientAudio?.setDucking(false);
    };
  }, [src]);

  const syncDuration = (el: HTMLAudioElement) => {
    const d = el.duration;
    if (Number.isFinite(d) && d > 0) {
      setDuration(d);
    } else if (el.seekable && el.seekable.length > 0) {
      const end = el.seekable.end(el.seekable.length - 1);
      if (Number.isFinite(end) && end > 0) setDuration(end);
    }
  };

  const togglePlay = async () => {
    const el = audioRef.current;
    if (!el) return;
    setPlayError(false);
    if (playing) {
      el.pause();
    } else {
      try {
        el.playbackRate = PLAYBACK_RATES[rateIndex];
        await el.play();
      } catch (err) {
        console.warn('[DiaryAudioPlayer] Falha ao reproduzir:', err);
        setPlayError(true);
      }
    }
  };

  const cycleRate = () => {
    const next = (rateIndex + 1) % PLAYBACK_RATES.length;
    setRateIndex(next);
    if (audioRef.current) {
      audioRef.current.playbackRate = PLAYBACK_RATES[next];
    }
  };

  const seekToBar = (idx: number) => {
    const el = audioRef.current;
    if (!el || !duration || !Number.isFinite(duration)) return;
    const ratio = (idx + 0.5) / WAVE_BARS.length;
    el.currentTime = ratio * duration;
    setCurrentTime(el.currentTime);
  };

  const fmt = (s: number) => {
    if (!Number.isFinite(s) || s < 0) return '00:00';
    const m = Math.floor(s / 60).toString().padStart(2, '0');
    const sec = Math.floor(s % 60).toString().padStart(2, '0');
    return `${m}:${sec}`;
  };

  const hasDuration = Number.isFinite(duration) && duration > 0;
  const progress = hasDuration
    ? Math.min(1, currentTime / duration)
    : playing
      ? ((currentTime % 8) / 8)
      : 0;

  return (
    <div
      className={
        compact
          ? 'mt-2 p-3 rounded-xl bg-[#0B142A]/90 border border-[#E2BC6B]/25 space-y-2'
          : 'my-6 p-4 rounded-2xl bg-gradient-to-br from-[#081126] via-[#0B1530] to-[#070D1E] border border-[#E2BC6B]/30 shadow-[0_12px_32px_rgba(0,0,0,0.45)] space-y-2.5'
      }
    >
      <audio
        ref={audioRef}
        src={src}
        preload="metadata"
        playsInline
        onLoadedMetadata={(e) => syncDuration(e.currentTarget)}
        onDurationChange={(e) => syncDuration(e.currentTarget)}
        onLoadedData={(e) => syncDuration(e.currentTarget)}
        onTimeUpdate={(e) => {
          setCurrentTime(e.currentTarget.currentTime || 0);
          syncDuration(e.currentTarget);
        }}
        onPlay={() => {
          setPlaying(true);
          setPlayError(false);
          ambientAudio?.setDucking(true);
        }}
        onPause={() => {
          setPlaying(false);
          ambientAudio?.setDucking(false);
        }}
        onEnded={() => {
          setPlaying(false);
          setCurrentTime(0);
          ambientAudio?.setDucking(false);
        }}
        onError={() => {
          setPlaying(false);
          setPlayError(true);
          ambientAudio?.setDucking(false);
        }}
      />

      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-2 text-[10.5px] font-serif tracking-widest uppercase text-[#E2BC6B]">
          <Volume2 className={`w-3.5 h-3.5 ${playing ? 'animate-pulse' : ''}`} />
          <span>{label}</span>
        </div>
        <button
          type="button"
          onClick={cycleRate}
          title="Alterar velocidade"
          className="px-2 py-0.5 rounded-full text-[10px] font-mono bg-[#122044] text-[#E2BC6B] border border-[#E2BC6B]/30 hover:bg-[#1A2E62] transition-colors"
        >
          {PLAYBACK_RATES[rateIndex]}x
        </button>
      </div>

      <div className="flex items-center gap-3">
        <button
          type="button"
          onClick={togglePlay}
          aria-label={playing ? 'Pausar áudio' : 'Ouvir áudio'}
          className={`shrink-0 flex items-center justify-center rounded-full bg-gradient-to-br from-[#E2BC6B] to-[#C29B48] text-[#050A18] shadow-[0_0_16px_rgba(226,188,107,0.35)] hover:brightness-110 active:scale-95 transition-all ${
            compact ? 'w-9 h-9' : 'w-11 h-11'
          }`}
        >
          {playing ? (
            <Pause className={compact ? 'w-4 h-4 fill-current' : 'w-5 h-5 fill-current'} />
          ) : (
            <Play className={`${compact ? 'w-4 h-4' : 'w-5 h-5'} fill-current ml-0.5`} />
          )}
        </button>

        {/* Onda sonora visual interativa */}
        <div className="flex-1 flex items-center gap-[3px] h-9 cursor-pointer select-none">
          {WAVE_BARS.map((heightRatio, idx) => {
            const barProgress = (idx + 1) / WAVE_BARS.length;
            const active = barProgress <= progress;
            return (
              <button
                key={idx}
                type="button"
                onClick={() => seekToBar(idx)}
                className="flex-1 h-full flex items-center justify-center group"
                aria-label={`Ir para ${Math.round((idx / WAVE_BARS.length) * 100)}%`}
              >
                <span
                  className={`w-full rounded-full transition-all duration-150 ${
                    active
                      ? 'bg-[#E2BC6B] shadow-[0_0_6px_rgba(226,188,107,0.45)]'
                      : 'bg-[#1E2E52] group-hover:bg-[#334A7C]'
                  } ${playing && active ? 'animate-pulse' : ''}`}
                  style={{ height: `${Math.round(heightRatio * 100)}%` }}
                />
              </button>
            );
          })}
        </div>

        <span className="shrink-0 font-mono text-[10.5px] text-[#94A3B8] tabular-nums">
          {hasDuration ? `${fmt(currentTime)} / ${fmt(duration)}` : fmt(currentTime)}
        </span>
      </div>

      {playError && (
        <div className="flex items-center justify-between gap-2 pt-1 text-[11px] font-serif text-rose-300">
          <span>Formato de áudio incompatível neste aparelho.</span>
          <a
            href={src}
            target="_blank"
            rel="noopener noreferrer"
            className="underline text-[#E2BC6B] shrink-0"
          >
            Abrir áudio ↗
          </a>
        </div>
      )}
    </div>
  );
}
