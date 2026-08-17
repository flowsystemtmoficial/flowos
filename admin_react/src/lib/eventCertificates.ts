interface CertificateBase {
  participantName: string;
  ctName: string;
  ctLogoUrl?: string | null;
  eventTitle: string;
  eventDate: number;
}

function safeName(text: string) {
  return text
    .replace(/[^\p{L}\p{N}\s_-]+/gu, "")
    .trim()
    .slice(0, 80);
}

function formatBrDate(ts: number) {
  return new Date(ts).toLocaleDateString("pt-BR", {
    day: "2-digit",
    month: "long",
    year: "numeric",
  });
}

function loadImageBase64(url: string): Promise<string | null> {
  return new Promise((resolve) => {
    if (!url) return resolve(null);
    const img = new Image();
    img.crossOrigin = "anonymous";
    img.onload = () => {
      try {
        const canvas = document.createElement("canvas");
        canvas.width = img.naturalWidth;
        canvas.height = img.naturalHeight;
        const ctx = canvas.getContext("2d");
        if (!ctx) return resolve(null);
        ctx.drawImage(img, 0, 0);
        resolve(canvas.toDataURL("image/png"));
      } catch {
        resolve(null);
      }
    };
    img.onerror = () => resolve(null);
    img.src = url;
  });
}

async function renderCertificate(
  params: CertificateBase & { title: string; body: string; footer?: string },
) {
  const { default: jsPDF } = await import("jspdf");
  const doc = new jsPDF({
    orientation: "landscape",
    unit: "pt",
    format: "a4",
  });
  const W = doc.internal.pageSize.getWidth();
  const H = doc.internal.pageSize.getHeight();

  doc.setFillColor(15, 15, 15);
  doc.rect(0, 0, W, H, "F");

  // Borda dupla com cantos chanfrados
  doc.setDrawColor(249, 115, 22);
  doc.setLineWidth(3);
  doc.rect(28, 28, W - 56, H - 56);
  doc.setLineWidth(1);
  doc.setDrawColor(180, 80, 10);
  doc.rect(38, 38, W - 76, H - 76);

  if (params.ctLogoUrl) {
    const dataUrl = await loadImageBase64(params.ctLogoUrl);
    if (dataUrl) {
      try {
        const logoMaxW = 110;
        const logoMaxH = 60;
        doc.addImage(dataUrl, "PNG", W / 2 - logoMaxW / 2, 56, logoMaxW, logoMaxH);
      } catch {
        // ignore
      }
    }
  }

  doc.setFont("helvetica", "bold");
  doc.setTextColor(255, 255, 255);
  doc.setFontSize(34);
  doc.text(params.title, W / 2, 160, { align: "center" });

  doc.setFont("helvetica", "normal");
  doc.setFontSize(14);
  doc.setTextColor(220, 220, 220);
  doc.text("Certificamos que", W / 2, 210, { align: "center" });

  doc.setFont("helvetica", "bold");
  doc.setFontSize(30);
  doc.setTextColor(249, 115, 22);
  doc.text(params.participantName.toUpperCase(), W / 2, 260, {
    align: "center",
    maxWidth: W - 120,
  });

  doc.setFont("helvetica", "normal");
  doc.setFontSize(13);
  doc.setTextColor(230, 230, 230);
  const bodyLines = doc.splitTextToSize(params.body, W - 160);
  doc.text(bodyLines, W / 2, 320, { align: "center" });

  doc.setFontSize(12);
  doc.setTextColor(200, 200, 200);
  doc.text(formatBrDate(params.eventDate), W / 2, H - 110, {
    align: "center",
  });

  doc.setDrawColor(120, 120, 120);
  doc.setLineWidth(0.7);
  doc.line(W / 2 - 110, H - 90, W / 2 + 110, H - 90);
  doc.setFont("helvetica", "bold");
  doc.setTextColor(255, 255, 255);
  doc.text(params.ctName, W / 2, H - 72, { align: "center" });
  doc.setFont("helvetica", "italic");
  doc.setFontSize(10);
  doc.setTextColor(160, 160, 160);
  doc.text("Assinatura digital — FitFlow", W / 2, H - 56, { align: "center" });

  if (params.footer) {
    doc.setFont("helvetica", "normal");
    doc.setFontSize(9);
    doc.setTextColor(150, 150, 150);
    doc.text(params.footer, W / 2, H - 44, { align: "center" });
  }

  return doc;
}

export async function generateSeminarCertificate(params: CertificateBase): Promise<void> {
  const doc = await renderCertificate({
    ...params,
    title: "CERTIFICADO DE PARTICIPAÇÃO",
    body: `participou do evento "${params.eventTitle}" promovido por ${params.ctName}, demonstrando dedicação, disciplina e comprometimento com a sua evolução nas artes marciais.`,
    footer: "Documento emitido eletronicamente pelo sistema FitFlow.",
  });
  doc.save(`certificado-${safeName(params.participantName)}-${safeName(params.eventTitle)}.pdf`);
}

export async function generateGraduationCertificate(
  params: CertificateBase & { fromLevel?: string; toLevel: string },
): Promise<void> {
  const transitionText = params.fromLevel
    ? `foi promovido(a) de ${params.fromLevel} para ${params.toLevel}`
    : `recebeu a graduação ${params.toLevel}`;
  const doc = await renderCertificate({
    ...params,
    title: "CERTIFICADO DE GRADUAÇÃO",
    body: `${transitionText} na cerimônia "${params.eventTitle}" realizada por ${params.ctName}, reconhecendo o mérito técnico, marcial e disciplinar atingido.`,
    footer: "Documento emitido eletronicamente pelo sistema FitFlow.",
  });
  doc.save(`graduacao-${safeName(params.participantName)}-${safeName(params.toLevel)}.pdf`);
}
