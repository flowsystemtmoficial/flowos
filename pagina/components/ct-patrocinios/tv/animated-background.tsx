"use client";

/** Fundo estático — blur animado contínua mata FPS em TV / Chromecast. */
export function AnimatedBackground() {
  return (
    <div className="pointer-events-none absolute inset-0 overflow-hidden">
      <div
        className="absolute inset-0 opacity-[0.05]"
        style={{
          backgroundImage:
            "linear-gradient(to right, currentColor 1px, transparent 1px), linear-gradient(to bottom, currentColor 1px, transparent 1px)",
          backgroundSize: "72px 72px",
        }}
      />
      <div className="absolute -top-40 left-1/4 h-[28rem] w-[28rem] rounded-full bg-ember/15 blur-[100px]" />
      <div className="absolute right-0 bottom-0 h-[22rem] w-[22rem] rounded-full bg-gold/10 blur-[90px]" />
      <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_center,transparent_45%,var(--background)_100%)]" />
    </div>
  );
}
