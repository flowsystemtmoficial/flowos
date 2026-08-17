/** Maps pathname to a short page title for mobile context. */
export function getPageTitle(pathname: string): string | null {
  const path = pathname.split("?")[0]?.split("#")[0] ?? pathname;

  if (path === "/") return "Início";

  const rules: Array<{ prefix: string; title: string; exact?: boolean }> = [
    { prefix: "/mensalidades/pix", title: "Pagamento Pix", exact: false },
    { prefix: "/membros", title: "Membros" },
    { prefix: "/financeiro", title: "Financeiro" },
    { prefix: "/academia", title: "Academia" },
    { prefix: "/marketing", title: "Marketing" },
    { prefix: "/loja", title: "Loja" },
    { prefix: "/configuracoes", title: "Configurações" },
    { prefix: "/gestao-presenca", title: "Presença" },
    { prefix: "/presenca", title: "Check-in" },
    { prefix: "/face-id", title: "Face ID" },
    { prefix: "/face-tracking", title: "Rastreamento facial" },
    { prefix: "/eventos", title: "Eventos" },
    { prefix: "/onboarding", title: "Configuração inicial" },
    { prefix: "/minhas-turmas-instrutor", title: "Minhas turmas" },
    { prefix: "/minhas-turmas", title: "Minhas turmas" },
    { prefix: "/mensalidades", title: "Mensalidades" },
    { prefix: "/minha-loja", title: "Minha loja" },
    { prefix: "/meus-eventos", title: "Meus eventos" },
    { prefix: "/notificacoes", title: "Notificações" },
    { prefix: "/crm", title: "CRM" },
    { prefix: "/validacao", title: "Validação" },
    { prefix: "/tarefas", title: "Tarefas" },
    { prefix: "/dominios", title: "Domínios" },
    { prefix: "/conta", title: "Conta" },
    { prefix: "/mapa", title: "Mapa Prospecção" },
    { prefix: "/calendario", title: "Calendário Editorial" },
    { prefix: "/backup", title: "Backup" },
  ];

  for (const rule of rules) {
    if (
      rule.exact ? path === rule.prefix : path === rule.prefix || path.startsWith(`${rule.prefix}/`)
    ) {
      return rule.title;
    }
  }

  return null;
}
