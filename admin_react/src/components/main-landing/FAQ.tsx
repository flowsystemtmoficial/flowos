import {
  Accordion,
  AccordionContent,
  AccordionItem,
  AccordionTrigger,
} from "@/components/ui/accordion";
import { FadeIn } from "@/components/motion";
import { PublicSection, PublicSectionHeader } from "@/components/public";
import {
  FAQ_CUSTOM_DOMAIN_ANSWER,
  FAQ_PLAN_UPGRADE_ANSWER,
  FAQ_SUPPORT_ANSWER,
  FAQ_WHITE_LABEL_ANSWER,
} from "@/lib/mainLandingPricing";

const faqs = [
  {
    q: "Qual a diferença entre Starter, Pro e White-label?",
    a: "Starter (R$ 67/mês) é ideal para Unidades menores, com limites de alunos e instrutores. Pro (R$ 97/mês) inclui tudo ilimitado, domínio próprio e recursos avançados. White-label (R$ 447/mês + setup) adiciona APK Android com ícone e nome da academia na gaveta do celular.",
  },
  {
    q: "O que é o plano White-label?",
    a: FAQ_WHITE_LABEL_ANSWER,
  },
  {
    q: "Posso começar no Starter e mudar depois?",
    a: FAQ_PLAN_UPGRADE_ANSWER,
  },
  {
    q: "Como funciona a migração dos dados do meu sistema atual?",
    a: "Nossa equipe importa gratuitamente seus alunos, mensalidades e histórico financeiro de qualquer planilha ou sistema. Em até 48h você está rodando 100% no FitFlow.",
  },
  {
    q: "Meus dados estão seguros? Vocês são compatíveis com a LGPD?",
    a: "Sim. Servidores em datacenter brasileiro, criptografia ponta a ponta, backups diários e total conformidade com a LGPD. Você é dono dos seus dados e pode exportar a qualquer momento.",
  },
  {
    q: "Preciso instalar algo no computador?",
    a: "Não. O FitFlow funciona 100% no navegador. Alunos podem instalar como PWA no celular — funciona como app, sem precisar baixar na loja. No White-label, há também APK Android com a marca do Unidade.",
  },
  {
    q: "Posso usar meu próprio domínio no site do Unidade?",
    a: FAQ_CUSTOM_DOMAIN_ANSWER,
  },
  {
    q: "Como funciona o Pix?",
    a: "Configure o Pix copia e cola em cada plano de mensalidade. O FitFlow exibe o QR Code para alunos no portal, matrícula e painel administrativo.",
  },
  {
    q: "Meus alunos precisam criar conta?",
    a: "Sim, mas o processo é simples: eles recebem convite por e-mail ou se cadastram pelo link público de matrícula. No portal, acessam mensalidades, turmas e eventos.",
  },
  {
    q: "O que são funcionalidades Beta?",
    a: "Eventos, Loja e Presença Facial estão em fase Beta — já funcionais e inclusas no Pro e White-label, com melhorias contínuas. Você pode ativá-las nas configurações do seu Unidade.",
  },
  {
    q: "Como funciona o suporte?",
    a: FAQ_SUPPORT_ANSWER,
  },
  {
    q: "Posso cancelar a qualquer momento?",
    a: "Starter e Pro: sim, sem multa. Cancele direto no painel com 1 clique. White-label: contrato mínimo de 12 meses; após esse período, cancelamento conforme contrato.",
  },
];

export function FAQ() {
  return (
    <PublicSection id="faq" className="py-24 md:py-32" containerClassName="max-w-3xl">
      <PublicSectionHeader
        align="center"
        title={
          <>
            Perguntas <span className="text-gradient-primary">frequentes</span>
          </>
        }
        description="Tudo que você precisa saber antes de começar."
      />

      <FadeIn delay={0.1}>
        <Accordion type="single" collapsible className="space-y-3">
          {faqs.map((f, i) => (
            <AccordionItem
              key={i}
              value={`item-${i}`}
              className="overflow-hidden rounded-xl bg-card px-5 shadow-card transition-all "
            >
              <AccordionTrigger className="py-5 text-left text-base font-bold hover:no-underline">
                {f.q}
              </AccordionTrigger>
              <AccordionContent className="pb-5 text-sm leading-relaxed text-muted-foreground font-medium">
                {f.a}
              </AccordionContent>
            </AccordionItem>
          ))}
        </Accordion>
      </FadeIn>
    </PublicSection>
  );
}
