"use client";

import { useEffect, useRef } from "react";
import { motion } from "motion/react";

/** Ambient gold/royal aurora + drifting particles behind the whole page. */
export function Aurora() {
  const ref = useRef<HTMLDivElement>(null);
  const videoRef = useRef<HTMLVideoElement>(null);

  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const onMove = (e: PointerEvent) => {
      el.style.setProperty("--mx", `${e.clientX}px`);
      el.style.setProperty("--my", `${e.clientY}px`);
    };
    window.addEventListener("pointermove", onMove);
    return () => window.removeEventListener("pointermove", onMove);
  }, []);

  useEffect(() => {
    const video = videoRef.current;
    if (!video) return;
    // iOS Safari ignores the `muted` IDL property set by React on some versions and
    // silently refuses autoplay unless it's also set imperatively before play() is called.
    video.muted = true;
    video.play().catch(() => {
      const resume = () => {
        video.play().catch(() => {});
      };
      document.addEventListener("touchstart", resume, { once: true });
      document.addEventListener("click", resume, { once: true });
    });
  }, []);

  const dots = Array.from({ length: 26 }, (_, i) => ({
    left: (i * 37) % 100,
    top: (i * 53) % 100,
    delay: (i % 9) * 0.7,
    size: 1 + (i % 3),
    royal: i % 3 === 0,
  }));

  return (
    <div ref={ref} aria-hidden className="pointer-events-none fixed inset-0 z-0 overflow-hidden">
      <div className="absolute inset-0 bg-background" />
      <video
        ref={videoRef}
        autoPlay
        loop
        muted
        playsInline
        // eslint-disable-next-line react/no-unknown-property
        webkit-playsinline="true"
        preload="auto"
        className="absolute inset-0 h-full w-full object-cover opacity-40"
        src="/assets/johntopteam.mp4"
      />
      <div className="absolute inset-0 bg-background/70" />
      <motion.div
        className="absolute -top-40 left-1/2 h-[60vh] w-[110vw] -translate-x-1/2 rounded-[50%] opacity-40 blur-[90px]"
        style={{ background: "var(--gradient-aurora)" }}
        animate={{ scale: [1, 1.12, 1], opacity: [0.28, 0.45, 0.28] }}
        transition={{ duration: 12, repeat: Infinity, ease: "easeInOut" }}
      />
      <motion.div
        className="absolute bottom-[-25vh] left-[-10vw] h-[55vh] w-[80vw] rounded-[50%] opacity-25 blur-[110px]"
        style={{ background: "var(--gradient-aurora)" }}
        animate={{ x: [0, 60, 0], opacity: [0.15, 0.3, 0.15] }}
        transition={{ duration: 16, repeat: Infinity, ease: "easeInOut" }}
      />
      <div
        className="absolute inset-0 opacity-70"
        style={{
          background:
            "radial-gradient(340px circle at var(--mx, 50%) var(--my, 20%), color-mix(in oklab, var(--gold) 16%, transparent), transparent 70%)",
        }}
      />
      {dots.map((d, i) => (
        <motion.span
          key={i}
          className={`absolute rounded-full ${d.royal ? "bg-royal/50" : "bg-gold/50"}`}
          style={{ left: `${d.left}%`, top: `${d.top}%`, width: d.size, height: d.size }}
          animate={{ y: [0, -30, 0], opacity: [0, 0.9, 0] }}
          transition={{ duration: 7 + (i % 5), repeat: Infinity, delay: d.delay, ease: "easeInOut" }}
        />
      ))}
      <div
        className="absolute inset-0 opacity-[0.06]"
        style={{
          backgroundImage:
            "linear-gradient(to right, var(--gold) 1px, transparent 1px), linear-gradient(to bottom, var(--gold) 1px, transparent 1px)",
          backgroundSize: "70px 70px",
          maskImage: "radial-gradient(circle at 50% 30%, black, transparent 75%)",
        }}
      />
    </div>
  );
}
