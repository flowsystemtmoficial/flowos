// AmbientMusic.ts
// Melodia instrumental procedural via Web Audio API
// Estilo piano minimalista / caixinha de música intimista (inspirado na trilha de Diário de uma Paixão)

class DiarySoundtrack {
  private ctx: AudioContext | null = null;
  private isPlaying = false;
  private timer: NodeJS.Timeout | null = null;
  private masterGain: GainNode | null = null;

  // Escala pentatônica/diatônica nostálgica (D, E, F#, A, B, C#) em oitavas quentes
  private notes = [
    146.83, // D3
    185.0,  // F#3
    220.0,  // A3
    246.94, // B3
    293.66, // D4
    329.63, // E4
    369.99, // F#4
    440.0,  // A4
    493.88, // B4
    554.37, // C#5
    587.33, // D5
  ];

  // Frases musicais calmas com pausas poéticas
  private melodyIndex = 0;
  private patterns = [
    [4, 6, 7, 9, 7],
    [3, 5, 6, 7, 5],
    [2, 4, 5, 7, 4],
    [0, 2, 4, 6, 4],
  ];

  private initContext() {
    if (!this.ctx) {
      const AudioContextClass =
        window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      this.ctx = new AudioContextClass();

      this.masterGain = this.ctx.createGain();
      this.masterGain.gain.setValueAtTime(0.3, this.ctx.currentTime);
      this.masterGain.connect(this.ctx.destination);
    }
    if (this.ctx.state === 'suspended') {
      this.ctx.resume();
    }
  }

  // Sintetiza um som orgânico de piano/caixa de música
  private playPianoNote(freq: number) {
    if (!this.ctx || !this.masterGain) return;

    const now = this.ctx.currentTime;

    // Filtro aveludado (corta agudos estridentes)
    const filter = this.ctx.createBiquadFilter();
    filter.type = 'lowpass';
    filter.frequency.setValueAtTime(950, now);
    filter.Q.setValueAtTime(2.0, now);

    // Ganho da nota com envelope de piano
    const noteGain = this.ctx.createGain();
    noteGain.gain.setValueAtTime(0.0001, now);
    noteGain.gain.exponentialRampToValueAtTime(0.28, now + 0.015);
    noteGain.gain.exponentialRampToValueAtTime(0.12, now + 0.35);
    noteGain.gain.exponentialRampToValueAtTime(0.0001, now + 2.8);

    // Oscilador fundamental (onda senoidal pura)
    const osc1 = this.ctx.createOscillator();
    osc1.type = 'sine';
    osc1.frequency.setValueAtTime(freq, now);

    // Oscilador harmônico (triângulo suave na oitava acima, mais baixo)
    const osc2 = this.ctx.createOscillator();
    osc2.type = 'triangle';
    osc2.frequency.setValueAtTime(freq * 2, now);
    const osc2Gain = this.ctx.createGain();
    osc2Gain.gain.setValueAtTime(0.12, now);
    osc2.connect(osc2Gain);
    osc2Gain.connect(noteGain);

    osc1.connect(noteGain);
    noteGain.connect(filter);
    filter.connect(this.masterGain);

    osc1.start(now);
    osc2.start(now);

    osc1.stop(now + 2.9);
    osc2.stop(now + 2.9);
  }

  private stepMelody() {
    if (!this.isPlaying || !this.ctx) return;

    const currentPattern = this.patterns[Math.floor(this.melodyIndex / 5) % this.patterns.length];
    const notePos = currentPattern[this.melodyIndex % currentPattern.length];
    const freq = this.notes[notePos] || 293.66;

    this.playPianoNote(freq);

    this.melodyIndex++;

    // Intervalo aleatório suave entre 1.4s e 2.2s para dar sensação humana de respiração
    const delay = 1400 + Math.random() * 800;
    this.timer = setTimeout(() => this.stepMelody(), delay);
  }

  public start(): boolean {
    if (this.isPlaying) return true;
    try {
      this.initContext();
      this.isPlaying = true;
      this.stepMelody();
      return true;
    } catch (e) {
      console.warn('[Audio] Não foi possível iniciar áudio:', e);
      return false;
    }
  }

  public stop() {
    this.isPlaying = false;
    if (this.timer) {
      clearTimeout(this.timer);
      this.timer = null;
    }
    if (this.masterGain && this.ctx) {
      try {
        const now = this.ctx.currentTime;
        this.masterGain.gain.setValueAtTime(this.masterGain.gain.value, now);
        this.masterGain.gain.linearRampToValueAtTime(0.0001, now + 0.08);
        setTimeout(() => {
          if (this.ctx && this.ctx.state !== 'closed') {
            this.ctx.suspend().catch(() => {});
          }
        }, 100);
      } catch {
        // Ignora
      }
    }
  }

  public toggle(): boolean {
    if (this.isPlaying) {
      this.stop();
      return false;
    } else {
      return this.start();
    }
  }

  public getStatus(): boolean {
    return this.isPlaying;
  }

  public setDucking(duck: boolean) {
    if (!this.masterGain || !this.ctx || !this.isPlaying) return;
    try {
      const now = this.ctx.currentTime;
      const target = duck ? 0.06 : 0.3;
      this.masterGain.gain.cancelScheduledValues(now);
      this.masterGain.gain.setValueAtTime(this.masterGain.gain.value, now);
      this.masterGain.gain.linearRampToValueAtTime(target, now + 0.35);
    } catch {
      // Ignora
    }
  }
}

// Singleton global para controle compartilhado e corte imediato no botão de camuflagem
export const ambientAudio = typeof window !== 'undefined' ? new DiarySoundtrack() : null;

