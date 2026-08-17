import { motion } from "framer-motion";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { Badge } from "@/components/ui/badge";
import {
  BarChart3,
  Users,
  Wallet,
  MessageCircle,
  Paintbrush,
  Globe,
  GraduationCap,
  CalendarDays,
  ShoppingBag,
  ScanFace,
} from "lucide-react";

type ModuleTab = {
  id: string;
  label: string;
  title: string;
  description: string;
  bullets: string[];
  beta?: boolean;
  preview: React.ReactNode;
};

function MockDashboard() {
  return (
    <div className="rounded-xl border border-border bg-background p-4 space-y-3">
      <div className="flex items-center justify-between">
        <span className="text-xs font-bold text-muted-foreground uppercase">Dashboard</span>
        <span className="text-[10px] text-success">● Ao vivo</span>
      </div>
      <div className="grid grid-cols-2 gap-2">
        {[
          { label: "Alunos ativos", value: "127", color: "text-primary" },
          { label: "Faturamento", value: "R$ 18.4k", color: "text-success" },
          { label: "Inadimplência", value: "4.2%", color: "text-warning" },
          { label: "Novos este mês", value: "+12", color: "text-info" },
        ].map((k) => (
          <div key={k.label} className="rounded-lg bg-secondary p-3">
            <div className="text-[10px] text-muted-foreground">{k.label}</div>
            <div className={`text-lg font-bold ${k.color}`}>{k.value}</div>
          </div>
        ))}
      </div>
      <div className="space-y-2">
        {["João Silva — Ativo", "Maria Costa — Pendente", "Pedro Lima — Ativo"].map((s) => (
          <div
            key={s}
            className="flex items-center gap-2 rounded-lg bg-secondary px-3 py-2 text-xs"
          >
            <Users className="h-3 w-3 text-primary" />
            {s}
          </div>
        ))}
      </div>
    </div>
  );
}

function MockFinanceiro() {
  return (
    <div className="rounded-xl border border-border bg-background p-4 space-y-3">
      <div className="flex items-center gap-2 text-xs font-bold text-danger">
        <Wallet className="h-4 w-4" />3 inadimplentes
      </div>
      {[
        { name: "Carlos M.", value: "R$ 197", days: "12 dias" },
        { name: "Ana R.", value: "R$ 197", days: "8 dias" },
        { name: "Lucas P.", value: "R$ 297", days: "5 dias" },
      ].map((item) => (
        <div
          key={item.name}
          className="flex items-center justify-between rounded-lg bg-secondary px-3 py-2.5"
        >
          <div>
            <div className="text-xs font-semibold">{item.name}</div>
            <div className="text-[10px] text-muted-foreground">{item.days} em atraso</div>
          </div>
          <div className="flex items-center gap-2">
            <span className="text-xs font-bold text-danger">{item.value}</span>
            <div className="rounded-md bg-success/20 p-1">
              <MessageCircle className="h-3 w-3 text-success" />
            </div>
          </div>
        </div>
      ))}
      <div className="rounded-lg border border-success/20 bg-success/5 px-3 py-2 text-[10px] text-success">
        Lembrete WhatsApp enviado automaticamente
      </div>
    </div>
  );
}

function MockMarketing() {
  return (
    <div className="rounded-xl border border-border bg-background p-4 space-y-3">
      <div className="flex items-center gap-2 text-xs font-bold">
        <Paintbrush className="h-4 w-4 text-info" />
        Editor Visual
      </div>
      <div className="rounded-lg bg-gradient-to-br from-primary/20 to-purple/10 p-4">
        <div className="text-[10px] font-bold uppercase text-primary">Hero</div>
        <div className="mt-1 text-sm font-bold">Unidade Pantera Negra</div>
        <div className="mt-1 text-[10px] text-muted-foreground">BJJ · Muay Thai · MMA</div>
      </div>
      <div className="flex items-center gap-2 rounded-lg bg-secondary px-3 py-2 text-xs">
        <Globe className="h-3 w-3 text-info" />
        pantera.fightflowtm.com.br
      </div>
      <div className="grid grid-cols-3 gap-1">
        {[1, 2, 3].map((n) => (
          <div key={n} className="aspect-square rounded-md bg-secondary" />
        ))}
      </div>
    </div>
  );
}

function MockAluno() {
  return (
    <div className="rounded-xl border border-border bg-background p-4 space-y-3">
      <div className="flex items-center gap-2 text-xs font-bold">
        <GraduationCap className="h-4 w-4 text-success" />
        Portal do Aluno
      </div>
      <div className="rounded-lg bg-secondary p-3">
        <div className="text-[10px] text-muted-foreground">Próxima mensalidade</div>
        <div className="mt-1 flex items-center justify-between">
          <span className="text-lg font-bold">R$ 197</span>
          <span className="rounded-full bg-warning/20 px-2 py-0.5 text-[10px] font-bold text-warning">
            Vence em 3 dias
          </span>
        </div>
      </div>
      <div className="rounded-lg border border-success/30 bg-success/5 p-3 text-center">
        <div className="text-[10px] text-muted-foreground">Pagar com PIX</div>
        <div className="mt-1 h-16 rounded bg-white/10 mx-auto w-16" />
      </div>
      <div className="text-[10px] text-muted-foreground">Turma: BJJ Avançado · Seg/Qua 19h</div>
    </div>
  );
}

function MockAvancado() {
  return (
    <div className="rounded-xl border border-[var(--purple)]/20 bg-background p-4 space-y-3">
      <div className="flex items-center justify-between">
        <span className="text-xs font-bold">Módulos Beta</span>
        <Badge className="border-0 bg-[var(--purple-soft)] text-[var(--purple)] text-[10px]">
          Beta
        </Badge>
      </div>
      {[
        { icon: CalendarDays, label: "Copa de Verão 2026", sub: "47 inscritos" },
        { icon: ShoppingBag, label: "Kimono Branco — R$ 289", sub: "12 em estoque" },
        { icon: ScanFace, label: "Kiosk Presença", sub: "Online · 23 hoje" },
      ].map(({ icon: Icon, label, sub }) => (
        <div key={label} className="flex items-center gap-3 rounded-lg bg-secondary px-3 py-2.5">
          <Icon className="h-4 w-4 text-[var(--purple)]" />
          <div>
            <div className="text-xs font-semibold">{label}</div>
            <div className="text-[10px] text-muted-foreground">{sub}</div>
          </div>
        </div>
      ))}
    </div>
  );
}

const modules: ModuleTab[] = [
  {
    id: "operacao",
    label: "Operação",
    title: "Dashboard e gestão do dia a dia",
    description:
      "Veja alunos, faturamento e crescimento em um painel único. Sem abrir 5 abas diferentes.",
    bullets: [
      "KPIs em tempo real",
      "Lista de alunos com filtros",
      "Turmas e categorias",
      "Onboarding guiado",
    ],
    preview: <MockDashboard />,
  },
  {
    id: "financeiro",
    label: "Financeiro",
    title: "Cobrança que funciona sozinha",
    description: "Pix integrado, lembretes WhatsApp e visão clara de quem está em atraso.",
    bullets: [
      "PIX e cartão automáticos",
      "Lista de inadimplentes",
      "Histórico de pagamentos",
      "Cupons de desconto",
    ],
    preview: <MockFinanceiro />,
  },
  {
    id: "marketing",
    label: "Marketing",
    title: "Site profissional sem designer",
    description: "Editor visual, domínio próprio e depoimentos moderados — tudo incluso no plano.",
    bullets: [
      "Editor visual da landing",
      "Subdomínio + domínio customizado",
      "Depoimentos no site",
      "SEO otimizado",
    ],
    preview: <MockMarketing />,
  },
  {
    id: "aluno",
    label: "Aluno",
    title: "Portal que o aluno adora usar",
    description: "Mensalidades, turmas e eventos num lugar só. PWA instalável no celular.",
    bullets: [
      "Pagamento PIX integrado",
      "Turmas e horários",
      "Inscrição em eventos",
      "PWA no celular",
    ],
    preview: <MockAluno />,
  },
  {
    id: "avancado",
    label: "Avançado",
    title: "Funcionalidades Beta inclusas",
    description:
      "Eventos, loja e presença facial já disponíveis. Ative nas configurações do seu Unidade.",
    bullets: [
      "Eventos com check-in QR",
      "Loja com checkout guest",
      "Presença facial kiosk",
      "Melhorias contínuas",
    ],
    beta: true,
    preview: <MockAvancado />,
  },
];

export function ModuleShowcase() {
  return (
    <section id="produto" className="relative py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-4 md:px-8">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.5 }}
          className="mx-auto max-w-2xl text-center"
        >
          <div className="mb-4 inline-block rounded-full bg-card/60 px-3 py-1 text-xs font-medium uppercase tracking-wider text-primary">
            Produto
          </div>
          <h2 className="text-3xl font-bold md:text-5xl">
            Veja por <span className="text-gradient-primary">dentro.</span>
          </h2>
          <p className="mt-4 text-muted-foreground md:text-lg">
            Explore cada módulo — interface real, sem promessas vazias.
          </p>
        </motion.div>

        <motion.div
          initial={{ opacity: 0, y: 24 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-60px" }}
          transition={{ duration: 0.5, delay: 0.1 }}
          className="mt-14"
        >
          <Tabs defaultValue="operacao" className="w-full">
            <TabsList className="mb-8 flex h-auto w-full flex-wrap justify-start gap-1 bg-secondary p-1 md:flex-nowrap md:overflow-x-auto">
              {modules.map((m) => (
                <TabsTrigger
                  key={m.id}
                  value={m.id}
                  className="flex-shrink-0 data-[state=active]:bg-primary data-[state=active]:text-black rounded-lg px-4 py-2 text-sm font-semibold"
                >
                  {m.label}
                  {m.beta && (
                    <span className="ml-1.5 rounded bg-[var(--purple-soft)] px-1.5 py-0.5 text-[9px] text-[var(--purple)]">
                      β
                    </span>
                  )}
                </TabsTrigger>
              ))}
            </TabsList>

            {modules.map((m) => (
              <TabsContent key={m.id} value={m.id} className="mt-0">
                <div className="grid items-center gap-10 lg:grid-cols-2">
                  <div>
                    {m.beta && (
                      <Badge className="mb-4 border-0 bg-[var(--purple-soft)] text-[var(--purple)] text-xs uppercase">
                        Beta
                      </Badge>
                    )}
                    <h3 className="text-2xl font-bold md:text-3xl">{m.title}</h3>
                    <p className="mt-4 text-muted-foreground md:text-lg">{m.description}</p>
                    <ul className="mt-6 space-y-3">
                      {m.bullets.map((b) => (
                        <li key={b} className="flex items-center gap-3 text-sm">
                          <BarChart3 className="h-4 w-4 flex-none text-primary" />
                          {b}
                        </li>
                      ))}
                    </ul>
                  </div>
                  <div className="relative">
                    <div
                      className="pointer-events-none absolute -inset-4 -z-10 rounded-2xl opacity-20 blur-2xl"
                      style={{ background: m.beta ? "var(--purple)" : "var(--primary)" }}
                    />
                    {m.preview}
                  </div>
                </div>
              </TabsContent>
            ))}
          </Tabs>
        </motion.div>
      </div>
    </section>
  );
}
