"use client";

import { useEffect, useMemo, useRef, useState, useCallback } from "react";
import Link from "next/link";
import {
  Play,
  Pause,
  RotateCcw,
  Trophy,
  Tv,
  Volume2,
  Maximize2,
  Search,
  Edit3,
  Undo2,
  Eye,
  EyeOff,
  Swords,
  ArrowLeft,
  X,
} from "lucide-react";
import type { OpemPublicBracketsData, PublicBracket, BracketCompetitor } from "@/lib/opem-event";

interface ScoreSnapshot {
  pointsA: number;
  advA: number;
  penA: number;
  pointsB: number;
  advB: number;
  penB: number;
}

const PRESETS = [
  { label: "3m Kids", seconds: 180 },
  { label: "4m Inf.", seconds: 240 },
  { label: "5m Branca/Master", seconds: 300 },
  { label: "6m Azul", seconds: 360 },
  { label: "7m Roxa", seconds: 420 },
  { label: "8m Marrom", seconds: 480 },
  { label: "10m Preta", seconds: 600 },
];

function suggestSecondsForDivision(label: string, belt: string) {
  const u = `${label} ${belt}`.toUpperCase();
  if (u.includes("MIRIM") || u.includes("4-5") || u.includes("6-7") || u.includes("8-9")) return 180;
  if (
    u.includes("KIDS") ||
    u.includes("INFANTIL") ||
    u.includes("10-11") ||
    u.includes("12-13") ||
    u.includes("14-15") ||
    ["CINZA", "AMARELA", "LARANJA", "VERDE"].some((b) => u.includes(b))
  ) {
    return 240;
  }
  if (u.includes("MASTER")) return 300;
  if (u.includes("PRETA")) return 600;
  if (u.includes("MARROM")) return 480;
  if (u.includes("ROXA")) return 420;
  if (u.includes("AZUL")) return 360;
  return 300;
}

function playBuzzerHorn() {
  if (typeof window === "undefined") return;
  try {
    const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    const ctx = new AudioCtx();
    const now = ctx.currentTime;
    for (const freq of [220, 277.18, 329.63, 440]) {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = "sawtooth";
      osc.frequency.setValueAtTime(freq, now);
      gain.gain.setValueAtTime(0.18, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + 1.45);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(now);
      osc.stop(now + 1.5);
    }
  } catch {
    // ignore audio block
  }
}

export function PlacarTvView({
  initialMatId = "1",
  tvOnly = false,
}: {
  initialMatId?: string;
  tvOnly?: boolean;
}) {
  const [brackets, setBrackets] = useState<PublicBracket[]>([]);
  const [eventTitle, setEventTitle] = useState("OPEN ITAPIPOCA JIU-JITSU");
  const [matId, setMatId] = useState(initialMatId);
  const [cleanTvMode, setCleanTvMode] = useState(tvOnly);

  const [divisionLabel, setDivisionLabel] = useState("GI · ADULTO · CATEGORIA OFICIAL");
  const [roundLabel, setRoundLabel] = useState("LUTA OFICIAL");
  const [nextFightLabel, setNextFightLabel] = useState("");

  const [nameA, setNameA] = useState("ATLETA 1");
  const [academyA, setAcademyA] = useState("EQUIPE / ACADEMIA");
  const [beltA, setBeltA] = useState("Azul");
  const [photoA, setPhotoA] = useState<string | null>(null);
  const [pointsA, setPointsA] = useState(0);
  const [advA, setAdvA] = useState(0);
  const [penA, setPenA] = useState(0);

  const [nameB, setNameB] = useState("ATLETA 2");
  const [academyB, setAcademyB] = useState("EQUIPE / ACADEMIA");
  const [beltB, setBeltB] = useState("Azul");
  const [photoB, setPhotoB] = useState<string | null>(null);
  const [pointsB, setPointsB] = useState(0);
  const [advB, setAdvB] = useState(0);
  const [penB, setPenB] = useState(0);

  const [initialSeconds, setInitialSeconds] = useState(300);
  const [remainingSeconds, setRemainingSeconds] = useState(300);
  const [isRunning, setIsRunning] = useState(false);
  const [timeExpired, setTimeExpired] = useState(false);

  const [history, setHistory] = useState<ScoreSnapshot[]>([]);
  const [showMatchModal, setShowMatchModal] = useState(false);
  const [showEditModal, setShowEditModal] = useState(false);
  const [showWinnerModal, setShowWinnerModal] = useState(false);
  const [searchQuery, setSearchQuery] = useState("");

  const [winnerSide, setWinnerSide] = useState<"A" | "B" | null>(null);
  const [winMethod, setWinMethod] = useState("POR PONTOS");

  const stateRef = useRef({ pointsA, advA, penA, pointsB, advB, penB });
  useEffect(() => {
    stateRef.current = { pointsA, advA, penA, pointsB, advB, penB };
  }, [pointsA, advA, penA, pointsB, advB, penB]);

  useEffect(() => {
    fetch("/api/brackets")
      .then((r) => r.json())
      .then((json) => {
        if (json.success && json.data) {
          const d = json.data as OpemPublicBracketsData;
          if (d.event?.title) setEventTitle(d.event.title.toUpperCase());
          setBrackets(d.brackets || []);
        }
      })
      .catch(() => {});
  }, []);

  // Sincronização em tempo real com o App (polling de 1s do estado do Tatame)
  useEffect(() => {
    let active = true;
    const poll = async () => {
      try {
        const res = await fetch(`/api/scoreboard?matId=${encodeURIComponent(matId)}`, {
          cache: "no-store",
        });
        const json = await res.json();
        if (!active || !json?.success || !json?.data) return;
        const remote = json.data;
        if (remote.eventTitle) setEventTitle(String(remote.eventTitle));
        if (remote.divisionLabel) setDivisionLabel(String(remote.divisionLabel));
        if (remote.roundLabel) setRoundLabel(String(remote.roundLabel));
        if (typeof remote.nextFightLabel === "string") setNextFightLabel(remote.nextFightLabel);
        if (remote.nameA) setNameA(String(remote.nameA));
        if (remote.academyA) setAcademyA(String(remote.academyA));
        if (remote.beltA) setBeltA(String(remote.beltA));
        setPhotoA(remote.photoA ? String(remote.photoA) : null);
        if (typeof remote.pointsA === "number") setPointsA(remote.pointsA);
        if (typeof remote.advA === "number") setAdvA(remote.advA);
        if (typeof remote.penA === "number") setPenA(remote.penA);
        if (remote.nameB) setNameB(String(remote.nameB));
        if (remote.academyB) setAcademyB(String(remote.academyB));
        if (remote.beltB) setBeltB(String(remote.beltB));
        setPhotoB(remote.photoB ? String(remote.photoB) : null);
        if (typeof remote.pointsB === "number") setPointsB(remote.pointsB);
        if (typeof remote.advB === "number") setAdvB(remote.advB);
        if (typeof remote.penB === "number") setPenB(remote.penB);
        if (typeof remote.initialDurationSeconds === "number") {
          setInitialSeconds(remote.initialDurationSeconds);
        }
        if (typeof remote.remainingSeconds === "number") {
          setRemainingSeconds(remote.remainingSeconds);
        }
        const remoteRun = Boolean(remote.isRunning);
        setIsRunning(remoteRun);
        if (remote.timeExpired) {
          setTimeExpired(true);
        } else if (remote.remainingSeconds > 0) {
          setTimeExpired(false);
        }
        setWinnerSide(remote.winnerSide === "A" || remote.winnerSide === "B" ? remote.winnerSide : null);
        if (remote.winMethod) setWinMethod(String(remote.winMethod));
      } catch {
        // ignore network hiccup
      }
    };
    poll();
    const id = setInterval(poll, 1000);
    return () => {
      active = false;
      clearInterval(id);
    };
  }, [matId]);

  useEffect(() => {
    if (!isRunning) return;
    const interval = setInterval(() => {
      setRemainingSeconds((prev) => {
        if (prev <= 1) {
          setIsRunning(false);
          setTimeExpired(true);
          playBuzzerHorn();
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    return () => clearInterval(interval);
  }, [isRunning]);

  const pushHistory = useCallback(() => {
    setHistory((prev) => [...prev.slice(-30), { ...stateRef.current }]);
  }, []);

  const handleUndo = useCallback(() => {
    setHistory((prev) => {
      if (prev.length === 0) return prev;
      const last = prev[prev.length - 1];
      setPointsA(last.pointsA);
      setAdvA(last.advA);
      setPenA(last.penA);
      setPointsB(last.pointsB);
      setAdvB(last.advB);
      setPenB(last.penB);
      setWinnerSide(null);
      return prev.slice(0, -1);
    });
  }, []);

  const updateScore = useCallback(
    (side: "A" | "B", field: "points" | "adv" | "pen", delta: number) => {
      pushHistory();
      if (side === "A") {
        if (field === "points") setPointsA((v) => Math.max(0, v + delta));
        if (field === "adv") setAdvA((v) => Math.max(0, v + delta));
        if (field === "pen") setPenA((v) => Math.max(0, v + delta));
      } else {
        if (field === "points") setPointsB((v) => Math.max(0, v + delta));
        if (field === "adv") setAdvB((v) => Math.max(0, v + delta));
        if (field === "pen") setPenB((v) => Math.max(0, v + delta));
      }
    },
    [pushHistory]
  );

  const toggleTimer = useCallback(() => {
    setIsRunning((prev) => {
      if (!prev && remainingSeconds <= 0) {
        setRemainingSeconds(initialSeconds);
        setTimeExpired(false);
      }
      setTimeExpired(false);
      return !prev;
    });
  }, [remainingSeconds, initialSeconds]);

  const resetAll = useCallback(
    (newDuration?: number, clearScores = false) => {
      setIsRunning(false);
      setTimeExpired(false);
      const dur = newDuration ?? initialSeconds;
      if (newDuration) setInitialSeconds(newDuration);
      setRemainingSeconds(dur);
      if (clearScores) {
        setPointsA(0);
        setAdvA(0);
        setPenA(0);
        setPointsB(0);
        setAdvB(0);
        setPenB(0);
        setWinnerSide(null);
        setHistory([]);
      }
    },
    [initialSeconds]
  );

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (showMatchModal || showEditModal || showWinnerModal) return;
      if (e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement) return;
      if (e.code === "Space") {
        e.preventDefault();
        toggleTimer();
      } else if (e.key.toLowerCase() === "r") {
        resetAll();
      } else if (e.key.toLowerCase() === "z") {
        handleUndo();
      } else if (e.key.toLowerCase() === "h") {
        setCleanTvMode((v) => !v);
      } else if (e.key.toLowerCase() === "q") {
        updateScore("A", "points", 2);
      } else if (e.key.toLowerCase() === "w") {
        updateScore("A", "points", 3);
      } else if (e.key.toLowerCase() === "e") {
        updateScore("A", "points", 4);
      } else if (e.key.toLowerCase() === "a") {
        updateScore("A", "adv", 1);
      } else if (e.key.toLowerCase() === "s") {
        updateScore("A", "pen", 1);
      } else if (e.key.toLowerCase() === "u") {
        updateScore("B", "points", 2);
      } else if (e.key.toLowerCase() === "i") {
        updateScore("B", "points", 3);
      } else if (e.key.toLowerCase() === "o") {
        updateScore("B", "points", 4);
      } else if (e.key.toLowerCase() === "j") {
        updateScore("B", "adv", 1);
      } else if (e.key.toLowerCase() === "k") {
        updateScore("B", "pen", 1);
      }
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [toggleTimer, resetAll, handleUndo, updateScore, showMatchModal, showEditModal, showWinnerModal]);

  const allMatches = useMemo(() => {
    const list: {
      divisionLabel: string;
      roundTitle: string;
      compA: BracketCompetitor | null;
      compB: BracketCompetitor | null;
      isClosed: boolean;
    }[] = [];

    for (const b of brackets) {
      const rounds = b.bracket?.rounds || [];
      for (const r of rounds) {
        const matches = r.matches || [];
        const roundTitle =
          matches.length === 1 ? "GRANDE FINAL" : matches.length === 2 ? "SEMIFINAL" : `RODADA ${r.roundIndex + 1}`;
        for (const m of matches) {
          if (!m.competitorA && !m.competitorB) continue;
          const q = searchQuery.trim().toLowerCase();
          const nA = m.competitorA?.name || "A definir";
          const nB = m.competitorB?.name || "A definir";
          if (
            q &&
            !b.divisionLabel.toLowerCase().includes(q) &&
            !nA.toLowerCase().includes(q) &&
            !nB.toLowerCase().includes(q)
          ) {
            continue;
          }
          list.push({
            divisionLabel: b.divisionLabel,
            roundTitle,
            compA: m.competitorA,
            compB: m.competitorB,
            isClosed: Boolean(m.competitorA && m.competitorB),
          });
        }
      }
    }
    return list.sort((a, b) => Number(b.isClosed) - Number(a.isClosed));
  }, [brackets, searchQuery]);

  const formatTime = (sec: number) => {
    const m = Math.floor(sec / 60)
      .toString()
      .padStart(2, "0");
    const s = (sec % 60).toString().padStart(2, "0");
    return `${m}:${s}`;
  };

  const toggleFullscreen = () => {
    if (typeof document === "undefined") return;
    if (!document.fullscreenElement) {
      document.documentElement.requestFullscreen().catch(() => {});
    } else {
      document.exitFullscreen().catch(() => {});
    }
  };

  const leadingSide =
    pointsA !== pointsB
      ? pointsA > pointsB
        ? "A"
        : "B"
      : advA !== advB
      ? advA > advB
        ? "A"
        : "B"
      : penA !== penB
      ? penA < penB
        ? "A"
        : "B"
      : null;

  return (
    <div className="flex h-screen w-screen flex-col overflow-hidden bg-[#07080C] text-white select-none">
      {/* Header Topo */}
      <header className="flex flex-wrap items-center justify-between gap-3 border-b border-white/10 bg-[#0E1017] px-5 py-2.5">
        <div className="flex items-center gap-3">
          {!cleanTvMode && (
            <Link
              href="/on-itapipoca/chaves"
              className="inline-flex items-center gap-1 rounded-lg border border-white/10 bg-white/5 px-2.5 py-1.5 text-xs text-white/70 hover:bg-white/10 hover:text-white"
            >
              <ArrowLeft className="size-3.5" /> Chaves
            </Link>
          )}
          <span className="rounded-lg bg-amber-400 px-3 py-1 text-xs font-black tracking-wider text-black">
            TATAME {matId}
          </span>
          <div>
            <div className="text-[11px] font-extrabold tracking-widest text-amber-400 uppercase">
              {eventTitle} • {roundLabel}
            </div>
            <div className="text-sm sm:text-base font-black tracking-tight text-white uppercase">
              {divisionLabel}
            </div>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          {cleanTvMode ? (
            <span className="inline-flex items-center gap-2 rounded-lg border border-emerald-500/40 bg-emerald-500/15 px-3 py-1 text-xs font-black tracking-wider text-emerald-300">
              <span className="size-2 rounded-full bg-emerald-400 animate-pulse" />
              PLACAR AO VIVO
            </span>
          ) : (
            <>
              {["1", "2", "3"].map((m) => (
                <button
                  key={m}
                  onClick={() => setMatId(m)}
                  className={`rounded-lg border px-2.5 py-1 text-xs font-bold transition ${
                    matId === m
                      ? "border-amber-400 bg-amber-400/20 text-amber-300"
                      : "border-white/10 bg-white/5 text-white/50 hover:text-white"
                  }`}
                >
                  Tatame {m}
                </button>
              ))}
              <button
                onClick={() => setShowMatchModal(true)}
                className="inline-flex items-center gap-1.5 rounded-lg bg-amber-400 px-3 py-1.5 text-xs font-black text-black hover:bg-amber-300"
              >
                <Swords className="size-3.5" /> Puxar Luta da Chave ({brackets.length})
              </button>
              <button
                onClick={() => setShowEditModal(true)}
                className="inline-flex items-center gap-1.5 rounded-lg border border-white/15 bg-white/5 px-3 py-1.5 text-xs font-bold text-white/80 hover:bg-white/10"
              >
                <Edit3 className="size-3.5" /> Editar Nomes
              </button>
              <button
                onClick={() => setCleanTvMode((v) => !v)}
                title="Modo TV Limpo (Tecla H)"
                className="inline-flex items-center gap-1 rounded-lg border border-white/15 bg-white/5 p-1.5 text-white/70 hover:text-white"
              >
                <Eye className="size-4" />
              </button>
              <button
                onClick={toggleFullscreen}
                title="Tela Cheia (Fullscreen)"
                className="inline-flex items-center gap-1 rounded-lg border border-white/15 bg-white/5 p-1.5 text-white/70 hover:text-white"
              >
                <Maximize2 className="size-4" />
              </button>
            </>
          )}
        </div>
      </header>

      {/* Área Central dos 2 Lutadores */}
      <div className="flex flex-1 flex-col divide-y-4 divide-black overflow-hidden">
        {/* Lutador A */}
        <FighterRow
          side="A"
          name={nameA}
          academy={academyA}
          belt={beltA}
          photoUrl={photoA}
          points={pointsA}
          adv={advA}
          pen={penA}
          isLeading={leadingSide === "A"}
          cleanTvMode={cleanTvMode}
          accentClass="border-emerald-500 from-[#0D2118] to-[#090B10]"
          badgeColor="bg-emerald-500/20 text-emerald-300 border-emerald-500/40"
          scoreBg="bg-emerald-500/20 border-emerald-500"
          stripeLabel="FAIXA VERDE / AMARELA"
          onUpdate={(field, delta) => updateScore("A", field, delta)}
        />

        {/* Lutador B */}
        <FighterRow
          side="B"
          name={nameB}
          academy={academyB}
          belt={beltB}
          photoUrl={photoB}
          points={pointsB}
          adv={advB}
          pen={penB}
          isLeading={leadingSide === "B"}
          cleanTvMode={cleanTvMode}
          accentClass="border-blue-500 from-[#0E1C36] to-[#090B10]"
          badgeColor="bg-blue-500/20 text-blue-300 border-blue-500/40"
          scoreBg="bg-blue-500/20 border-blue-500"
          stripeLabel="KIMONO AZUL / OFICIAL"
          onUpdate={(field, delta) => updateScore("B", field, delta)}
        />
      </div>

      {/* Barra Inferior do Cronômetro e Controles */}
      <div
        className={`flex w-full flex-wrap items-center ${
          cleanTvMode ? "justify-center" : "justify-between"
        } gap-4 border-t border-white/10 bg-[#0E1017] px-6 py-3`}
      >
        <div className={`flex items-center gap-3 ${cleanTvMode ? "w-full" : ""}`}>
          <button
            onClick={cleanTvMode ? undefined : toggleTimer}
            className={`flex items-center justify-center gap-3 rounded-2xl border-2 px-6 py-2 transition ${
              cleanTvMode ? "w-full" : ""
            } ${
              timeExpired || remainingSeconds <= 10
                ? "border-red-500 bg-red-500/20 text-red-400 animate-pulse"
                : remainingSeconds <= 30
                ? "border-amber-500 bg-amber-500/20 text-amber-300"
                : isRunning
                ? "border-emerald-500 bg-emerald-500/15 text-emerald-400"
                : "border-white/30 bg-white/5 text-white"
            }`}
          >
            {!cleanTvMode &&
              (isRunning ? <Pause className="size-9 fill-current" /> : <Play className="size-9 fill-current" />)}
            <span className="font-mono text-5xl sm:text-6xl font-black tracking-tight">
              {formatTime(remainingSeconds)}
            </span>
          </button>

          {timeExpired && (
            <span className="rounded-xl bg-red-600 px-4 py-2 text-sm font-black tracking-wider text-white uppercase animate-bounce">
              🔔 FIM DE TEMPO!
            </span>
          )}
        </div>

        {!cleanTvMode && (
          <div className="flex flex-wrap items-center gap-1.5">
            {PRESETS.map((p) => (
              <button
                key={p.label}
                onClick={() => resetAll(p.seconds)}
                className={`rounded-lg border px-2.5 py-1.5 text-xs font-bold transition ${
                  initialSeconds === p.seconds
                    ? "border-amber-400 bg-amber-400/20 text-amber-300"
                    : "border-white/10 bg-white/5 text-white/70 hover:text-white"
                }`}
              >
                {p.label}
              </button>
            ))}
            <button
              onClick={() => setRemainingSeconds((s) => Math.min(3600, s + 10))}
              className="rounded-lg border border-white/10 bg-white/5 px-2.5 py-1.5 text-xs font-bold text-white/70 hover:text-white"
            >
              +10s
            </button>
            <button
              onClick={() => setRemainingSeconds((s) => Math.max(0, s - 10))}
              className="rounded-lg border border-white/10 bg-white/5 px-2.5 py-1.5 text-xs font-bold text-white/70 hover:text-white"
            >
              -10s
            </button>
          </div>
        )}

        {!cleanTvMode && (
          <div className="flex flex-wrap items-center gap-2">
            <button
              onClick={playBuzzerHorn}
              title="Tocar Sirene / Gongo"
              className="inline-flex items-center gap-1.5 rounded-lg border border-white/15 bg-white/5 px-3 py-2 text-xs font-bold text-white/80 hover:bg-white/10"
            >
              <Volume2 className="size-4 text-amber-400" /> Gongo
            </button>
            {history.length > 0 && (
              <button
                onClick={handleUndo}
                className="inline-flex items-center gap-1.5 rounded-lg border border-orange-400/50 bg-orange-400/10 px-3 py-2 text-xs font-bold text-orange-300"
              >
                <Undo2 className="size-4" /> Desfazer
              </button>
            )}
            <button
              onClick={() => resetAll(undefined, true)}
              className="inline-flex items-center gap-1.5 rounded-lg border border-white/15 bg-white/5 px-3 py-2 text-xs font-bold text-white/80 hover:bg-white/10"
            >
              <RotateCcw className="size-4" /> Nova Luta
            </button>
            <button
              onClick={() => setShowWinnerModal(true)}
              className="inline-flex items-center gap-1.5 rounded-lg bg-amber-400 px-4 py-2 text-xs font-black text-black hover:bg-amber-300"
            >
              <Trophy className="size-4" /> Declarar Vencedor
            </button>
          </div>
        )}
      </div>

      {/* Barra de Próxima Luta */}
      {nextFightLabel && (
        <div className="flex items-center justify-between bg-[#141824] px-6 py-1.5 text-xs">
          <div className="flex items-center gap-2 truncate">
            <span className="rounded bg-sky-500/20 px-2 py-0.5 font-black text-sky-400">
              🔥 PRÓXIMA LUTA (AQUECIMENTO)
            </span>
            <span className="font-bold text-white truncate">{nextFightLabel}</span>
          </div>
          {!cleanTvMode && (
            <button onClick={() => setNextFightLabel("")} className="text-white/40 hover:text-white">
              <X className="size-4" />
            </button>
          )}
        </div>
      )}

      {/* Modal Selecionar Luta da Chave */}
      {showMatchModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4">
          <div className="flex max-h-[85vh] w-full max-w-2xl flex-col rounded-2xl border border-white/15 bg-[#12151E] p-5">
            <div className="flex items-center justify-between pb-3">
              <div>
                <h2 className="text-base font-black text-white uppercase">
                  Puxar Luta Oficial das Chaves
                </h2>
                <p className="text-xs text-white/50">
                  Selecione qualquer luta para carregar atletas, fotos, faixa e tempo automaticamente
                </p>
              </div>
              <button onClick={() => setShowMatchModal(false)} className="text-white/50 hover:text-white">
                <X className="size-5" />
              </button>
            </div>

            <div className="relative mb-3">
              <Search className=" absolute left-3 top-2.5 size-4 text-amber-400" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Pesquisar atleta, faixa, peso ou categoria..."
                className="w-full rounded-xl border border-white/10 bg-white/5 py-2 pl-9 pr-4 text-sm text-white outline-none focus:border-amber-400"
              />
            </div>

            <div className="flex-1 space-y-2 overflow-y-auto pr-1">
              {allMatches.map((item, idx) => {
                const nA = item.compA?.name || "— Aguardando —";
                const nB = item.compB?.name || "— Aguardando —";
                return (
                  <div
                    key={idx}
                    className={`flex flex-wrap items-center justify-between gap-3 rounded-xl border p-3 ${
                      item.isClosed
                        ? "border-emerald-500/35 bg-emerald-500/10"
                        : "border-white/10 bg-white/5"
                    }`}
                  >
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center gap-2 text-[11px] font-bold text-amber-400">
                        <span>{item.roundTitle}</span>
                        <span>•</span>
                        <span className="truncate text-white/70">{item.divisionLabel}</span>
                      </div>
                      <div className="mt-1 text-sm font-black text-white">
                        {nA} <span className="text-amber-400">⚡ VS ⚡</span> {nB}
                      </div>
                    </div>
                    <div className="flex items-center gap-2">
                      <button
                        onClick={() => {
                          setNextFightLabel(`${nA} vs ${nB} (${item.divisionLabel})`);
                          setShowMatchModal(false);
                        }}
                        className="rounded-lg border border-sky-400/40 bg-sky-400/10 px-2.5 py-1.5 text-xs font-bold text-sky-300"
                      >
                        Pôr na Fila
                      </button>
                      <button
                        onClick={() => {
                          const bA = item.compA?.belt || "Azul";
                          const bB = item.compB?.belt || bA;
                          const dur = suggestSecondsForDivision(item.divisionLabel, bA);
                          setDivisionLabel(item.divisionLabel.toUpperCase());
                          setRoundLabel(item.roundTitle);
                          setNameA((item.compA?.name || "ATLETA 1").toUpperCase());
                          setAcademyA((item.compA?.academy || "EQUIPE").toUpperCase());
                          setBeltA(bA);
                          setPhotoA(item.compA?.photoUrl || null);
                          setNameB((item.compB?.name || "ATLETA 2").toUpperCase());
                          setAcademyB((item.compB?.academy || "EQUIPE").toUpperCase());
                          setBeltB(bB);
                          setPhotoB(item.compB?.photoUrl || null);
                          resetAll(dur, true);
                          setShowMatchModal(false);
                        }}
                        className="rounded-lg bg-amber-400 px-3 py-1.5 text-xs font-black text-black hover:bg-amber-300"
                      >
                        Carregar no Placar
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        </div>
      )}

      {/* Modal Editar Nomes Manualmente */}
      {showEditModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4">
          <div className="w-full max-w-lg rounded-2xl border border-white/15 bg-[#12151E] p-5 space-y-3">
            <div className="flex items-center justify-between">
              <h2 className="text-base font-black text-white uppercase">Editar Atletas e Categoria</h2>
              <button onClick={() => setShowEditModal(false)} className="text-white/50 hover:text-white">
                <X className="size-5" />
              </button>
            </div>
            <input
              value={divisionLabel}
              onChange={(e) => setDivisionLabel(e.target.value.toUpperCase())}
              placeholder="Categoria / Divisão"
              className="w-full rounded-lg border border-white/15 bg-white/5 px-3 py-2 text-sm text-white"
            />
            <div className="grid grid-cols-2 gap-2">
              <input
                value={nameA}
                onChange={(e) => setNameA(e.target.value.toUpperCase())}
                placeholder="Nome Atleta 1"
                className="rounded-lg border border-white/15 bg-white/5 px-3 py-2 text-sm text-white"
              />
              <input
                value={academyA}
                onChange={(e) => setAcademyA(e.target.value.toUpperCase())}
                placeholder="Academia Atleta 1"
                className="rounded-lg border border-white/15 bg-white/5 px-3 py-2 text-sm text-white"
              />
              <input
                value={nameB}
                onChange={(e) => setNameB(e.target.value.toUpperCase())}
                placeholder="Nome Atleta 2"
                className="rounded-lg border border-white/15 bg-white/5 px-3 py-2 text-sm text-white"
              />
              <input
                value={academyB}
                onChange={(e) => setAcademyB(e.target.value.toUpperCase())}
                placeholder="Academia Atleta 2"
                className="rounded-lg border border-white/15 bg-white/5 px-3 py-2 text-sm text-white"
              />
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <button
                onClick={() => setShowEditModal(false)}
                className="rounded-lg bg-amber-400 px-4 py-2 text-xs font-black text-black"
              >
                Concluir
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal Declarar Vencedor */}
      {showWinnerModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/80 p-4">
          <div className="w-full max-w-md rounded-2xl border border-white/15 bg-[#12151E] p-5 space-y-4">
            <h2 className="text-base font-black text-amber-400 uppercase">🏆 Declarar Vencedor no Telão</h2>
            <div className="grid grid-cols-2 gap-3">
              <button
                onClick={() => {
                  setIsRunning(false);
                  setWinnerSide("A");
                  setWinMethod(`PONTOS (${pointsA} x ${pointsB})`);
                  setShowWinnerModal(false);
                  playBuzzerHorn();
                }}
                className="rounded-xl border border-emerald-500 bg-emerald-500/20 p-3 text-left hover:bg-emerald-500/30"
              >
                <div className="text-xs text-emerald-300 font-bold">VENCEDOR ATLETA 1</div>
                <div className="mt-1 font-black text-white truncate">{nameA}</div>
              </button>
              <button
                onClick={() => {
                  setIsRunning(false);
                  setWinnerSide("B");
                  setWinMethod(`PONTOS (${pointsB} x ${pointsA})`);
                  setShowWinnerModal(false);
                  playBuzzerHorn();
                }}
                className="rounded-xl border border-blue-500 bg-blue-500/20 p-3 text-left hover:bg-blue-500/30"
              >
                <div className="text-xs text-blue-300 font-bold">VENCEDOR ATLETA 2</div>
                <div className="mt-1 font-black text-white truncate">{nameB}</div>
              </button>
            </div>
            <button
              onClick={() => setShowWinnerModal(false)}
              className="w-full rounded-lg border border-white/15 py-2 text-xs text-white/60"
            >
              Cancelar
            </button>
          </div>
        </div>
      )}

      {/* Overlay de Campeão */}
      {winnerSide && (
        <div
          onClick={() => setWinnerSide(null)}
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/90 p-6"
        >
          <div className="max-w-xl w-full rounded-3xl border-2 border-amber-400 bg-gradient-to-b from-amber-500/20 to-[#11131A] p-8 text-center">
            <Trophy className="mx-auto size-16 text-amber-400" />
            <div className="mt-2 text-sm font-black tracking-widest text-amber-400 uppercase">
              🏆 VENCEDOR OFICIAL DA LUTA 🏆
            </div>
            <div className="mt-1 text-xs text-white/60">{divisionLabel}</div>
            <div className="mt-5 text-4xl font-black text-white">
              {winnerSide === "A" ? nameA : nameB}
            </div>
            <div className="mt-1 text-base font-bold text-amber-300">
              {winnerSide === "A" ? academyA : academyB}
            </div>
            <div className="mt-4 inline-block rounded-lg bg-white/10 px-4 py-1.5 text-xs font-extrabold text-white">
              VITÓRIA POR {winMethod}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

function FighterRow({
  name,
  academy,
  belt,
  photoUrl,
  points,
  adv,
  pen,
  isLeading,
  cleanTvMode,
  accentClass,
  badgeColor,
  scoreBg,
  stripeLabel,
  onUpdate,
}: {
  side: "A" | "B";
  name: string;
  academy: string;
  belt: string;
  photoUrl: string | null;
  points: number;
  adv: number;
  pen: number;
  isLeading: boolean;
  cleanTvMode: boolean;
  accentClass: string;
  badgeColor: string;
  scoreBg: string;
  stripeLabel: string;
  onUpdate: (field: "points" | "adv" | "pen", delta: number) => void;
}) {
  return (
    <div className={`flex flex-1 items-center justify-between gap-4 border-l-8 bg-gradient-to-r px-6 py-3 ${accentClass}`}>
      <div className="min-w-0 flex-1">
        <div className="flex items-center gap-4">
          <div className="flex size-16 sm:size-20 shrink-0 items-center justify-center overflow-hidden rounded-2xl border-2 border-white/20 bg-white/10 text-xl font-black">
            {photoUrl ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={photoUrl} alt={name} className="size-full object-cover" />
            ) : (
              name.slice(0, 2)
            )}
          </div>
          <div className="min-w-0 flex-1">
            <div className="flex flex-wrap items-center gap-2">
              <span className={`rounded border px-2 py-0.5 text-[10px] font-black uppercase ${badgeColor}`}>
                FAIXA {belt}
              </span>
              <span className="text-[10px] font-extrabold tracking-wider text-white/50">
                {stripeLabel}
              </span>
              {isLeading && (
                <span className="rounded bg-amber-400/20 px-2 py-0.5 text-[10px] font-black text-amber-300">
                  ★ VENCENDO
                </span>
              )}
            </div>
            <div className="truncate text-2xl sm:text-4xl font-black tracking-tight text-white">
              {name}
            </div>
            <div className="truncate text-sm sm:text-base font-semibold text-white/70">
              {academy}
            </div>
          </div>
        </div>

        {!cleanTvMode && (
          <div className="mt-3 flex flex-wrap gap-1.5">
            <button
              onClick={() => onUpdate("points", 2)}
              className="rounded-lg border border-white/20 bg-white/10 px-2.5 py-1 text-xs font-extrabold hover:bg-white/20"
            >
              +2 Queda/Rasp.
            </button>
            <button
              onClick={() => onUpdate("points", 3)}
              className="rounded-lg border border-white/20 bg-white/10 px-2.5 py-1 text-xs font-extrabold hover:bg-white/20"
            >
              +3 Passagem
            </button>
            <button
              onClick={() => onUpdate("points", 4)}
              className="rounded-lg border border-white/20 bg-white/10 px-2.5 py-1 text-xs font-extrabold hover:bg-white/20"
            >
              +4 Montada/Costas
            </button>
            <button
              onClick={() => onUpdate("adv", 1)}
              className="rounded-lg border border-amber-400/40 bg-amber-400/15 px-2.5 py-1 text-xs font-extrabold text-amber-300"
            >
              +Vant
            </button>
            <button
              onClick={() => onUpdate("pen", 1)}
              className="rounded-lg border border-red-400/40 bg-red-400/15 px-2.5 py-1 text-xs font-extrabold text-red-300"
            >
              +Pun
            </button>
            <button
              onClick={() => onUpdate("points", -1)}
              className="rounded-lg border border-white/10 bg-white/5 px-2 py-1 text-xs text-white/60"
            >
              -1 Pt
            </button>
            <button
              onClick={() => onUpdate("adv", -1)}
              className="rounded-lg border border-white/10 bg-white/5 px-2 py-1 text-xs text-white/60"
            >
              -Vant
            </button>
            <button
              onClick={() => onUpdate("pen", -1)}
              className="rounded-lg border border-white/10 bg-white/5 px-2 py-1 text-xs text-white/60"
            >
              -Pun
            </button>
          </div>
        )}
      </div>

      {/* Caixas de Pontuação */}
      <div className="flex items-center gap-2.5">
        <div
          onClick={() => onUpdate("adv", 1)}
          onContextMenu={(e) => {
            e.preventDefault();
            onUpdate("adv", -1);
          }}
          className="flex w-24 sm:w-28 cursor-pointer flex-col items-center justify-center rounded-2xl border border-amber-400 bg-amber-400/15 py-2"
        >
          <span className="text-[10px] font-black tracking-widest text-amber-300">VANTAGEM</span>
          <span className="text-4xl sm:text-6xl font-black text-amber-300">{adv}</span>
        </div>

        <div
          onClick={() => onUpdate("pen", 1)}
          onContextMenu={(e) => {
            e.preventDefault();
            onUpdate("pen", -1);
          }}
          className="flex w-24 sm:w-28 cursor-pointer flex-col items-center justify-center rounded-2xl border border-red-500 bg-red-500/15 py-2"
        >
          <span className="text-[10px] font-black tracking-widest text-red-400">PUNIÇÃO</span>
          <span className="text-4xl sm:text-6xl font-black text-red-400">{pen}</span>
        </div>

        <div
          onClick={cleanTvMode ? undefined : () => onUpdate("points", 2)}
          onContextMenu={(e) => {
            if (cleanTvMode) return;
            e.preventDefault();
            onUpdate("points", -1);
          }}
          className={`flex w-32 sm:w-44 cursor-pointer flex-col items-center justify-center rounded-2xl border-2 py-2 ${scoreBg}`}
        >
          <span className="text-xs font-black tracking-widest text-white/90">PONTOS</span>
          <span className="text-6xl sm:text-8xl font-black text-white">{points}</span>
        </div>
      </div>
    </div>
  );
}

export default function PlacarTvPage() {
  return <PlacarTvView />;
}

