'use client';

import React, { useEffect, useRef } from 'react';

interface Star {
  x: number;
  y: number;
  radius: number;
  baseAlpha: number;
  pulseSpeed: number;
  phase: number;
  color: 'gold' | 'blue' | 'white';
}

export function StarrySkyBackground() {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;

    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    let animationFrameId: number;
    let width = 0;
    let height = 0;

    const prefersReducedMotion =
      typeof window !== 'undefined' &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    // Inicializa estrelas
    let stars: Star[] = [];

    const handleResize = () => {
      width = window.innerWidth;
      height = window.innerHeight;
      const dpr = Math.min(window.devicePixelRatio || 1, 1.5);
      canvas.width = width * dpr;
      canvas.height = height * dpr;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

      // Quantidade de estrelas proporcional à tela (leve para celular)
      const count = Math.min(Math.floor((width * height) / 9000), 75);
      stars = [];
      for (let i = 0; i < count; i++) {
        const rand = Math.random();
        stars.push({
          x: Math.random() * width,
          y: Math.random() * height,
          radius: Math.random() * 1.4 + 0.6,
          baseAlpha: Math.random() * 0.45 + 0.35,
          pulseSpeed: Math.random() * 0.02 + 0.008,
          phase: Math.random() * Math.PI * 2,
          color: rand < 0.5 ? 'gold' : rand < 0.8 ? 'blue' : 'white',
        });
      }

      if (prefersReducedMotion) {
        drawScene(0);
      }
    };

    const drawScene = (time: number) => {
      ctx.clearRect(0, 0, width, height);

      // 1. Gradiente de Fundo do Céu Noturno
      const bgGrad = ctx.createLinearGradient(0, 0, width * 0.3, height);
      bgGrad.addColorStop(0, '#050A18');
      bgGrad.addColorStop(0.5, '#0B1736');
      bgGrad.addColorStop(1, '#12264E');
      ctx.fillStyle = bgGrad;
      ctx.fillRect(0, 0, width, height);

      // 2. Ondas e Espirais de Van Gogh (pinceladas sutis no céu)
      const swirlShift = prefersReducedMotion ? 0 : time * 0.0003;
      ctx.save();
      ctx.lineWidth = 18;
      ctx.lineCap = 'round';

      // Espiral Celeste 1 (Azul Índigo)
      ctx.strokeStyle = 'rgba(28, 56, 110, 0.16)';
      ctx.beginPath();
      ctx.ellipse(
        width * 0.45 + Math.sin(swirlShift) * 20,
        height * 0.28,
        width * 0.4,
        height * 0.18,
        -0.25,
        0,
        Math.PI * 1.6
      );
      ctx.stroke();

      // Espiral Celeste 2 (Dourado Suave do Vento)
      ctx.lineWidth = 14;
      ctx.strokeStyle = 'rgba(226, 188, 107, 0.08)';
      ctx.beginPath();
      ctx.ellipse(
        width * 0.5 + Math.cos(swirlShift * 0.8) * 15,
        height * 0.32,
        width * 0.32,
        height * 0.14,
        -0.2,
        0.2,
        Math.PI * 1.5
      );
      ctx.stroke();

      // Espiral Celeste 3 (Inferior sutil)
      ctx.lineWidth = 22;
      ctx.strokeStyle = 'rgba(20, 42, 85, 0.14)';
      ctx.beginPath();
      ctx.ellipse(
        width * 0.35,
        height * 0.72 + Math.sin(swirlShift * 0.5) * 10,
        width * 0.45,
        height * 0.16,
        0.15,
        0,
        Math.PI * 1.8
      );
      ctx.stroke();
      ctx.restore();

      // 3. Lua Crescente Dourada de Van Gogh (Canto Superior Direito)
      const moonX = width - Math.min(width * 0.14, 75);
      const moonY = Math.min(height * 0.1, 70);
      const moonRadius = 18;

      // Halo da lua
      const moonGlow = ctx.createRadialGradient(
        moonX,
        moonY,
        moonRadius * 0.5,
        moonX,
        moonY,
        moonRadius * 3.5
      );
      moonGlow.addColorStop(0, 'rgba(248, 231, 185, 0.22)');
      moonGlow.addColorStop(0.5, 'rgba(226, 188, 107, 0.08)');
      moonGlow.addColorStop(1, 'transparent');
      ctx.fillStyle = moonGlow;
      ctx.beginPath();
      ctx.arc(moonX, moonY, moonRadius * 3.5, 0, Math.PI * 2);
      ctx.fill();

      // Corpo da Lua Crescente
      ctx.save();
      ctx.fillStyle = '#F8E7B9';
      ctx.shadowColor = 'rgba(226, 188, 107, 0.6)';
      ctx.shadowBlur = 10;
      ctx.beginPath();
      ctx.arc(moonX, moonY, moonRadius, 0.8, Math.PI * 1.8, false);
      ctx.bezierCurveTo(
        moonX + moonRadius * 0.2,
        moonY - moonRadius * 0.6,
        moonX + moonRadius * 0.2,
        moonY + moonRadius * 0.6,
        moonX + Math.cos(0.8) * moonRadius,
        moonY + Math.sin(0.8) * moonRadius
      );
      ctx.closePath();
      ctx.fill();
      ctx.restore();

      // 4. Estrelas Cintilantes com Halos Orgânicos
      for (const s of stars) {
        const pulse = prefersReducedMotion
          ? 0.5
          : (Math.sin(time * s.pulseSpeed + s.phase) + 1) / 2;
        const currentAlpha = s.baseAlpha * (0.6 + pulse * 0.5);

        // Cor da estrela
        let colorStr = `rgba(242, 236, 225, ${currentAlpha})`;
        let haloColor = `rgba(242, 236, 225, ${currentAlpha * 0.25})`;
        if (s.color === 'gold') {
          colorStr = `rgba(226, 188, 107, ${currentAlpha})`;
          haloColor = `rgba(226, 188, 107, ${currentAlpha * 0.35})`;
        } else if (s.color === 'blue') {
          colorStr = `rgba(125, 211, 252, ${currentAlpha})`;
          haloColor = `rgba(125, 211, 252, ${currentAlpha * 0.28})`;
        }

        // Halo suave nas estrelas mais brilhantes
        if (s.radius > 1.1) {
          ctx.beginPath();
          ctx.fillStyle = haloColor;
          ctx.arc(s.x, s.y, s.radius * 3.2, 0, Math.PI * 2);
          ctx.fill();
        }

        // Núcleo da estrela
        ctx.beginPath();
        ctx.fillStyle = colorStr;
        ctx.arc(s.x, s.y, s.radius, 0, Math.PI * 2);
        ctx.fill();
      }
    };

    handleResize();
    window.addEventListener('resize', handleResize);

    let lastTime = 0;
    const loop = (currentTime: number) => {
      // Limita a taxa de atualização para economizar bateria móvel (~30-60 fps)
      if (currentTime - lastTime > 28) {
        lastTime = currentTime;
        drawScene(currentTime);
      }
      if (!prefersReducedMotion) {
        animationFrameId = requestAnimationFrame(loop);
      }
    };

    if (!prefersReducedMotion) {
      animationFrameId = requestAnimationFrame(loop);
    }

    return () => {
      window.removeEventListener('resize', handleResize);
      cancelAnimationFrame(animationFrameId);
    };
  }, []);

  return (
    <canvas
      ref={canvasRef}
      className="fixed inset-0 w-full h-full pointer-events-none z-0"
      style={{ display: 'block' }}
    />
  );
}

