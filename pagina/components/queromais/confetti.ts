"use client";

type Particle = {
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  color: string;
  rotation: number;
  vr: number;
  life: number;
  maxLife: number;
};

const COLORS = ["#f2b542", "#f7dfa6", "#e8823c", "#fff6e6", "#8b3fd6"];

let canvas: HTMLCanvasElement | null = null;
let ctx: CanvasRenderingContext2D | null = null;
let particles: Particle[] = [];
let rafId: number | null = null;

function ensureCanvas() {
  if (canvas) return;
  canvas = document.createElement("canvas");
  canvas.style.position = "fixed";
  canvas.style.inset = "0";
  canvas.style.width = "100vw";
  canvas.style.height = "100vh";
  canvas.style.pointerEvents = "none";
  canvas.style.zIndex = "9999";
  document.body.appendChild(canvas);
  ctx = canvas.getContext("2d");
  resize();
  window.addEventListener("resize", resize);
}

function resize() {
  if (!canvas || !ctx) return;
  const dpr = window.devicePixelRatio || 1;
  canvas.width = window.innerWidth * dpr;
  canvas.height = window.innerHeight * dpr;
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
}

function loop() {
  if (!ctx || !canvas) return;
  const w = canvas.width / (window.devicePixelRatio || 1);
  const h = canvas.height / (window.devicePixelRatio || 1);
  ctx.clearRect(0, 0, w, h);

  for (const p of particles) {
    p.vy += 0.14;
    p.x += p.vx;
    p.y += p.vy;
    p.rotation += p.vr;
    p.life -= 1;

    ctx.save();
    ctx.translate(p.x, p.y);
    ctx.rotate(p.rotation);
    ctx.globalAlpha = Math.max(p.life / p.maxLife, 0);
    ctx.fillStyle = p.color;
    ctx.fillRect(-p.size / 2, -p.size / 2, p.size, p.size * 0.6);
    ctx.restore();
  }

  particles = particles.filter((p) => p.life > 0 && p.y < h + 40);

  if (particles.length > 0) {
    rafId = requestAnimationFrame(loop);
  } else {
    rafId = null;
  }
}

export function fireConfetti(x: number, y: number) {
  if (typeof window === "undefined") return;
  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

  ensureCanvas();

  const count = 30;
  for (let i = 0; i < count; i++) {
    const angle = -Math.PI / 2 + (Math.random() - 0.5) * Math.PI * 1.1;
    const speed = 3.5 + Math.random() * 6.5;
    const maxLife = 50 + Math.random() * 30;
    particles.push({
      x,
      y,
      vx: Math.cos(angle) * speed,
      vy: Math.sin(angle) * speed,
      size: 5 + Math.random() * 6,
      color: COLORS[Math.floor(Math.random() * COLORS.length)],
      rotation: Math.random() * Math.PI,
      vr: (Math.random() - 0.5) * 0.5,
      life: maxLife,
      maxLife,
    });
  }

  if (rafId === null) rafId = requestAnimationFrame(loop);
}

export function fireConfettiFromEvent(e: { clientX: number; clientY: number }) {
  fireConfetti(e.clientX, e.clientY);
}

/**
 * target="_blank" backgrounds this tab the instant the new one opens, and browsers throttle
 * rAF in background tabs — so the confetti would only actually render once the visitor comes
 * back. Delaying the navigation a beat lets the burst play out on the still-focused tab first.
 */
export function openWithConfetti(
  e: { preventDefault: () => void; clientX: number; clientY: number },
  href: string,
  delay = 550,
) {
  e.preventDefault();
  fireConfetti(e.clientX, e.clientY);
  window.setTimeout(() => {
    window.open(href, "_blank", "noopener,noreferrer");
  }, delay);
}
