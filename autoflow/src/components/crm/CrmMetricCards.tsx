import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { useLocation } from "wouter";
import { adminPath } from "@/lib/urls";

type SummaryCards = {
  todayPending: number;
  stuckPilots: number;
  withoutNextAction: number;
  noResponseFollowUp: number;
  hotLeads: number;
  linkNotSent: number;
  pixReal: number;
  dueTomorrow: number;
};

type Metrics = {
  total: number;
  novo: number;
  contatado: number;
  respondeu: number;
  piloto_aceito: number;
  cliente_pagante: number;
};

type Props = {
  summaryCards: SummaryCards;
  metrics: Metrics;
};

export function CrmMetricCards({ summaryCards, metrics }: Props) {
  const [, setLocation] = useLocation();

  const cards = [
    {
      title: "Ações pendentes hoje",
      value: summaryCards.todayPending,
      href: adminPath("/crm"),
    },
    {
      title: "Pilotos travados",
      value: summaryCards.stuckPilots,
      href: adminPath("/crm/leads?pilot=1"),
    },
    {
      title: "Sem próxima ação",
      value: summaryCards.withoutNextAction,
      href: adminPath("/crm/leads?noAction=1"),
    },
    {
      title: "Sem resposta",
      value: summaryCards.noResponseFollowUp,
      href: adminPath("/crm/leads?noResponse=1"),
    },
    {
      title: "Leads quentes",
      value: summaryCards.hotLeads,
      href: adminPath("/crm/leads"),
    },
    {
      title: "Link não enviado",
      value: summaryCards.linkNotSent,
      href: adminPath("/crm/leads"),
    },
    {
      title: "Pix real",
      value: summaryCards.pixReal,
      href: adminPath("/crm/leads"),
    },
    {
      title: "Para amanhã",
      value: summaryCards.dueTomorrow,
      href: adminPath("/crm/leads?tomorrow=1"),
    },
  ];

  return (
    <div className="grid gap-3 grid-cols-2 md:grid-cols-4">
      {cards.map((c) => (
        <Card
          key={c.title}
          className="cursor-pointer hover:border-primary transition-colors"
          onClick={() => setLocation(c.href)}
        >
          <CardHeader className="pb-1 pt-3 px-3">
            <CardTitle className="text-xs font-medium text-muted-foreground">
              {c.title}
            </CardTitle>
          </CardHeader>
          <CardContent className="px-3 pb-3">
            <p className="text-2xl font-bold">{c.value}</p>
          </CardContent>
        </Card>
      ))}
      <Card className="col-span-2 md:col-span-4 bg-muted/30">
        <CardContent className="py-3 flex flex-wrap gap-4 text-sm">
          <span>
            <strong>{metrics.total}</strong> leads
          </span>
          <span>{metrics.novo} novos</span>
          <span>{metrics.contatado} contatados</span>
          <span>{metrics.respondeu} responderam</span>
          <span>{metrics.piloto_aceito} pilotos</span>
          <span>{metrics.cliente_pagante} pagantes</span>
        </CardContent>
      </Card>
    </div>
  );
}

