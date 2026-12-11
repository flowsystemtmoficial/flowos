export function buildReelScriptTemplate(opts?: {
  theme?: string;
  durationSeconds?: number;
}): string {
  const theme = opts?.theme?.trim() || "Tema do Reels";
  const duration = opts?.durationSeconds ?? 30;

  return `# Roteiro Reels — FightFlow

**Tema:** ${theme}
**Duração:** ${duration} segundos

## Cena 1 — 0s a 4s

**Imagem/Vídeo:** Descreva a cena visual.
**Texto na tela:**
"Texto curto na tela"

**Narração:**
"Texto da narração."

---

## Cena 2 — 4s a 8s

**Imagem/Vídeo:** Descreva a cena visual.
**Texto na tela:**
"Texto curto na tela"

**Narração:**
"Texto da narração."

---

## Cena 3 — 8s a 13s

**Imagem/Vídeo:** Descreva a cena visual.
**Texto na tela:**
"Texto curto na tela"

**Narração:**
"Texto da narração."

---

## Cena 4 — 13s a 18s

**Imagem/Vídeo:** Descreva a cena visual.
**Texto na tela:**
"Texto curto na tela"

**Narração:**
"Texto da narração."

---

## Cena 5 — 18s a 24s

**Imagem/Vídeo:** Descreva a cena visual.
**Texto na tela:**
"Texto curto na tela"

**Narração:**
"Texto da narração."

---

## Cena 6 — 24s a ${duration}s

**Imagem/Vídeo:** Descreva a cena visual.
**Texto na tela:**
"Texto curto na tela"

**Narração:**
"Texto da narração."

---

# Texto final na tela

"Mensagem de fechamento do vídeo."

# CTA

"Chamada para ação (ex.: Chame no direct)."

# Legenda

Escreva a legenda completa para o Instagram aqui.

# Hashtags

#FightFlow
#SistemaParaCT
#ArtesMarciais
`;
}
