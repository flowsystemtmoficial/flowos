import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import {
  POST_TYPE_LABELS,
  type EditorialPostType,
} from "@/lib/editorialPostTypes";

export type EditorialPostExportInput = {
  title: string;
  caption: string;
  hashtags: string;
  scheduledAt: Date;
  status: string;
  statusLabel: string;
  isPosted: boolean;
  views: number;
  likes: number;
  comments: number;
  campaign?: string;
  mediaType: "image" | "video";
  postType: EditorialPostType;
  postTypeLabel: string;
  script?: string;
  instagramMediaId?: string;
};

export type EditorialInstagramProfileExport = {
  instagramUsername: string;
  bio: string;
  followersCount: number;
  highlights: string[];
};

export type EditorialCalendarExportPayload = {
  meta: {
    exportedAt: string;
    version: 3;
    purpose: "Relatório Calendário Editorial — FightFlow (Mentor IA)";
    filters: {
      searchTerm: string;
      statusFilter: string;
      postTypeFilter: string;
    };
  };
  instagramProfile: EditorialInstagramProfileExport | null;
  summary: {
    totalPosts: number;
    postedOnInstagram: number;
    scheduled: number;
    drafts: number;
    publishedStatus: number;
    errors: number;
    totalViews: number;
    totalLikes: number;
    totalComments: number;
    totalEngagement: number;
  };
  posts: Array<{
    title: string;
    caption: string;
    hashtags: string;
    scheduledAt: string;
    scheduledAtLabel: string;
    status: string;
    statusLabel: string;
    isPosted: boolean;
    views: number;
    likes: number;
    comments: number;
    engagement: number;
    campaign?: string;
    mediaType: string;
    postType: string;
    postTypeLabel: string;
    script?: string;
    instagramMediaId?: string;
  }>;
};

const STATUS_LABELS: Record<string, string> = {
  draft: "Rascunho",
  scheduled: "Agendado",
  published: "Publicado",
  error: "Erro",
};

export function buildEditorialCalendarExport(
  posts: EditorialPostExportInput[],
  filters: { searchTerm: string; statusFilter: string; postTypeFilter: string },
  instagramProfile?: EditorialInstagramProfileExport | null,
): EditorialCalendarExportPayload {
  const sorted = [...posts].sort(
    (a, b) => b.scheduledAt.getTime() - a.scheduledAt.getTime(),
  );

  const summary = {
    totalPosts: sorted.length,
    postedOnInstagram: sorted.filter((p) => p.isPosted).length,
    scheduled: sorted.filter((p) => p.status === "scheduled").length,
    drafts: sorted.filter((p) => p.status === "draft").length,
    publishedStatus: sorted.filter((p) => p.status === "published").length,
    errors: sorted.filter((p) => p.status === "error").length,
    totalViews: sorted.reduce((s, p) => s + p.views, 0),
    totalLikes: sorted.reduce((s, p) => s + p.likes, 0),
    totalComments: sorted.reduce((s, p) => s + p.comments, 0),
    totalEngagement: sorted.reduce((s, p) => s + p.likes + p.comments, 0),
  };

  return {
    meta: {
      exportedAt: new Date().toISOString(),
      version: 3,
      purpose: "Relatório Calendário Editorial — FightFlow (Mentor IA)",
      filters,
    },
    instagramProfile: instagramProfile ?? null,
    summary,
    posts: sorted.map((p) => ({
      title: p.title,
      caption: p.caption,
      hashtags: p.hashtags,
      scheduledAt: p.scheduledAt.toISOString(),
      scheduledAtLabel: format(p.scheduledAt, "dd/MM/yyyy HH:mm", { locale: ptBR }),
      status: p.status,
      statusLabel: p.statusLabel,
      isPosted: p.isPosted,
      views: p.views,
      likes: p.likes,
      comments: p.comments,
      engagement: p.likes + p.comments,
      campaign: p.campaign,
      mediaType: p.mediaType === "video" ? "Vídeo" : "Foto",
      postType: p.postType,
      postTypeLabel: p.postTypeLabel,
      script: p.script,
      instagramMediaId: p.instagramMediaId,
    })),
  };
}

export function buildEditorialMentorReportMarkdown(
  payload: EditorialCalendarExportPayload,
): string {
  const { meta, summary, posts, instagramProfile } = payload;
  const filterLines: string[] = [];
  if (meta.filters.searchTerm.trim()) {
    filterLines.push(`- Busca: "${meta.filters.searchTerm.trim()}"`);
  }
  if (meta.filters.statusFilter !== "all") {
    filterLines.push(
      `- Status: ${STATUS_LABELS[meta.filters.statusFilter] ?? meta.filters.statusFilter}`,
    );
  }
  if (meta.filters.postTypeFilter !== "all") {
    filterLines.push(
      `- Tipo: ${POST_TYPE_LABELS[meta.filters.postTypeFilter as EditorialPostType] ?? meta.filters.postTypeFilter}`,
    );
  }

  const lines: string[] = [
    "# Relatório — Calendário Editorial (FightFlow)",
    "",
    `**Gerado em:** ${format(new Date(meta.exportedAt), "dd/MM/yyyy HH:mm", { locale: ptBR })}`,
    "",
    "## Contexto para o Mentor IA",
    "",
    "Use este relatório para analisar o calendário de conteúdo do Instagram, sugerir melhorias de legenda, hashtags, frequência, horários e priorizar posts pendentes ou com baixo desempenho.",
    "",
  ];

  if (filterLines.length > 0) {
    lines.push("### Filtros aplicados na exportação", "", ...filterLines, "");
  }

  lines.push("## Perfil do Instagram", "");
  if (instagramProfile) {
    const handle = instagramProfile.instagramUsername
      ? `@${instagramProfile.instagramUsername.replace(/^@/, "")}`
      : "—";
    lines.push(
      `- **Nome / usuário:** ${handle}`,
      `- **Seguidores atuais:** ${instagramProfile.followersCount.toLocaleString("pt-BR")}`,
      "",
      "**Bio:**",
      "",
      instagramProfile.bio || "_Sem bio cadastrada_",
      "",
      "**Destaques:**",
      "",
    );
    if (instagramProfile.highlights.length > 0) {
      instagramProfile.highlights.forEach((h) => lines.push(`- ${h}`));
    } else {
      lines.push("_Nenhum destaque cadastrado_");
    }
    lines.push("");
  } else {
    lines.push(
      "_Perfil do Instagram não preenchido no calendário editorial._",
      "",
    );
  }

  lines.push(
    "## Resumo executivo",
    "",
    `| Métrica | Valor |`,
    `| --- | --- |`,
    `| Total de posts no recorte | ${summary.totalPosts} |`,
    `| Postados no Instagram (flag) | ${summary.postedOnInstagram} |`,
    `| Agendados | ${summary.scheduled} |`,
    `| Rascunhos | ${summary.drafts} |`,
    `| Status publicado | ${summary.publishedStatus} |`,
    `| Com erro | ${summary.errors} |`,
    `| Visualizações (soma) | ${summary.totalViews} |`,
    `| Curtidas (soma) | ${summary.totalLikes} |`,
    `| Comentários (soma) | ${summary.totalComments} |`,
    `| Engajamento (curtidas + comentários) | ${summary.totalEngagement} |`,
    "",
    "## Posts",
    "",
  );

  if (posts.length === 0) {
    lines.push("_Nenhum post no recorte exportado._");
  } else {
    posts.forEach((post, index) => {
      lines.push(
        `### ${index + 1}. ${post.title}`,
        "",
        `- **Data agendada:** ${post.scheduledAtLabel}`,
        `- **Status:** ${post.statusLabel} (\`${post.status}\`)`,
        `- **Tipo de post:** ${post.postTypeLabel} (\`${post.postType}\`)`,
        `- **Postado no Instagram:** ${post.isPosted ? "Sim" : "Não"}`,
        `- **Arquivo de mídia:** ${post.mediaType}`,
        `- **Campanha:** ${post.campaign || "—"}`,
        `- **Métricas:** ${post.views} views · ${post.likes} curtidas · ${post.comments} comentários (engajamento: ${post.engagement})`,
      );
      if (post.instagramMediaId) {
        lines.push(`- **ID mídia Instagram:** \`${post.instagramMediaId}\``);
      }
      if (post.script?.trim()) {
        lines.push("", "**Roteiro:**", "", post.script.trim(), "");
      }
      lines.push(
        "",
        "**Legenda (publicação):**",
        "",
        post.caption || "_Sem legenda_",
        "",
        "**Hashtags:**",
        "",
        post.hashtags || "_Sem hashtags_",
        "",
        "---",
        "",
      );
    });
  }

  lines.push(
    "## Perguntas sugeridas ao Mentor",
    "",
    "1. A bio e os destaques estão alinhados com a estratégia de conteúdo?",
    "2. Quais posts deveriam ser priorizados para publicação esta semana?",
    "3. Há padrões de horário ou tipo de mídia com melhor desempenho?",
    "4. Sugira melhorias de legenda, hashtags e ideias para novos destaques.",
    "5. Proponha um plano editorial para os próximos 7 dias com base no histórico e no perfil.",
    "",
  );

  return lines.join("\n");
}

export function downloadEditorialJson(
  payload: EditorialCalendarExportPayload,
  filename?: string,
) {
  const name =
    filename ??
    `fightflow-calendario-editorial-${new Date().toISOString().slice(0, 10)}.json`;
  const blob = new Blob([JSON.stringify(payload, null, 2)], {
    type: "application/json;charset=utf-8",
  });
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = name;
  anchor.click();
  URL.revokeObjectURL(url);
}
