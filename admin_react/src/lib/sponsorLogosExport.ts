import JSZip from "jszip";

export type SponsorLogoExport = {
  name: string;
  logoUrl: string;
};

function safeFileBase(name: string): string {
  const base = name
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .replace(/[^a-zA-Z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .toLowerCase();
  return base.slice(0, 60) || "patrocinador";
}

function extensionFromBlob(blob: Blob, url: string): string {
  const unidade = blob.type;
  if (unidade.includes("png")) return "png";
  if (unidade.includes("jpeg") || unidade.includes("jpg")) return "jpg";
  if (unidade.includes("webp")) return "webp";
  if (unidade.includes("gif")) return "gif";
  if (unidade.includes("svg")) return "svg";
  const pathMatch = url.split("?")[0].match(/\.(png|jpe?g|webp|gif|svg)$/i);
  if (pathMatch) return pathMatch[1].toLowerCase().replace("jpeg", "jpg");
  return "png";
}

function downloadBlob(blob: Blob, filename: string) {
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = filename;
  document.body.appendChild(anchor);
  anchor.click();
  anchor.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export async function downloadSponsorLogosZip(
  sponsors: SponsorLogoExport[],
  zipBaseName = "patrocinadores",
): Promise<{ ok: number; failed: number }> {
  const withLogo = sponsors.filter((s) => s.logoUrl?.trim());
  if (withLogo.length === 0) {
    throw new Error("Nenhum patrocinador com logo disponível.");
  }

  const zip = new JSZip();
  const usedNames = new Set<string>();
  let failed = 0;

  for (let index = 0; index < withLogo.length; index++) {
    const sponsor = withLogo[index];
    try {
      const res = await fetch(sponsor.logoUrl);
      if (!res.ok) throw new Error("fetch failed");
      const blob = await res.blob();
      const ext = extensionFromBlob(blob, sponsor.logoUrl);
      let base = `${String(index + 1).padStart(2, "0")}-${safeFileBase(sponsor.name)}`;
      let fileName = `${base}.${ext}`;
      let suffix = 1;
      while (usedNames.has(fileName)) {
        fileName = `${base}-${suffix}.${ext}`;
        suffix += 1;
      }
      usedNames.add(fileName);
      zip.file(fileName, blob);
    } catch {
      failed += 1;
    }
  }

  const ok = usedNames.size;
  if (ok === 0) {
    throw new Error("Não foi possível baixar nenhuma imagem.");
  }

  const zipBlob = await zip.generateAsync({ type: "blob" });
  const date = new Date().toISOString().slice(0, 10);
  downloadBlob(zipBlob, `${zipBaseName}-logos-${date}.zip`);
  return { ok, failed };
}
