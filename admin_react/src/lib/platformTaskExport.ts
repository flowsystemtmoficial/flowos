export type PlatformTaskExportRow = {
  title: string;
  description: string;
  status: string;
  priority: string;
  assignee: string;
  createdAt: string;
  dueAt: string;
};

export async function downloadTasksPdf(
  rows: PlatformTaskExportRow[],
  title = "Tarefas da plataforma",
) {
  const [{ jsPDF }, autoTableModule] = await Promise.all([
    import("jspdf"),
    import("jspdf-autotable"),
  ]);
  const autoTable = autoTableModule.default;
  const doc = new jsPDF({ orientation: "landscape", unit: "mm", format: "a4" });
  doc.setFontSize(14);
  doc.text(title, 14, 16);
  doc.setFontSize(9);
  doc.text(`Gerado em ${new Date().toLocaleString("pt-BR")}`, 14, 22);

  autoTable(doc, {
    startY: 26,
    head: [
      ["Título", "Descrição", "Status", "Prioridade", "Responsável", "Criada em", "Vencimento"],
    ],
    body: rows.map((r) => [
      r.title,
      r.description,
      r.status,
      r.priority,
      r.assignee,
      r.createdAt,
      r.dueAt,
    ]),
    styles: { fontSize: 8, cellPadding: 2 },
    headStyles: { fillColor: [37, 99, 235] },
    columnStyles: {
      0: { cellWidth: 42 },
      1: { cellWidth: 48 },
      2: { cellWidth: 24 },
      3: { cellWidth: 22 },
      4: { cellWidth: 36 },
      5: { cellWidth: 28 },
      6: { cellWidth: 28 },
    },
  });

  doc.save(`fitflow-tarefas-${Date.now()}.pdf`);
}

export async function downloadTasksXlsx(rows: PlatformTaskExportRow[], sheetName = "Tarefas") {
  const XLSX = await import("xlsx");
  const wb = XLSX.utils.book_new();
  const ws = XLSX.utils.json_to_sheet(
    rows.map((r) => ({
      Título: r.title,
      Descrição: r.description,
      Status: r.status,
      Prioridade: r.priority,
      Responsável: r.assignee,
      "Criada em": r.createdAt,
      Vencimento: r.dueAt,
    })),
  );
  XLSX.utils.book_append_sheet(wb, ws, sheetName.slice(0, 31));
  XLSX.writeFile(wb, `fitflow-tarefas-${Date.now()}.xlsx`);
}
