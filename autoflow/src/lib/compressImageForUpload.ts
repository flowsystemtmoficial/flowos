function shouldPreserveImageAlpha(file: File): boolean {
  if (file.type === "image/png" || file.type === "image/webp") return true;
  const lower = file.name.toLowerCase();
  return lower.endsWith(".png") || lower.endsWith(".webp");
}

/** Redimensiona e comprime imagens antes do upload ao Convex storage. */
export async function compressImageForUpload(
  file: File,
  maxWidth = 1920,
  quality = 0.82,
): Promise<File> {
  if (!file.type.startsWith("image/")) return file;
  if (file.type === "image/gif") return file;

  const preserveAlpha = shouldPreserveImageAlpha(file);
  const bitmap = await createImageBitmap(file);
  const scale = Math.min(1, maxWidth / bitmap.width);
  const w = Math.max(1, Math.round(bitmap.width * scale));
  const h = Math.max(1, Math.round(bitmap.height * scale));

  const canvas = document.createElement("canvas");
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext("2d");
  if (!ctx) {
    bitmap.close();
    return file;
  }

  if (!preserveAlpha) {
    ctx.fillStyle = "#ffffff";
    ctx.fillRect(0, 0, w, h);
  }

  ctx.drawImage(bitmap, 0, 0, w, h);
  bitmap.close();

  const baseName = file.name.replace(/\.[^.]+$/, "") || "image";

  if (preserveAlpha) {
    const blob = await new Promise<Blob>((resolve, reject) => {
      canvas.toBlob(
        (b) => (b ? resolve(b) : reject(new Error("Falha ao comprimir imagem"))),
        "image/png",
      );
    });
    return new File([blob], `${baseName}.png`, { type: "image/png" });
  }

  const blob = await new Promise<Blob>((resolve, reject) => {
    canvas.toBlob(
      (b) => (b ? resolve(b) : reject(new Error("Falha ao comprimir imagem"))),
      "image/jpeg",
      quality,
    );
  });

  return new File([blob], `${baseName}.jpg`, { type: "image/jpeg" });
}
