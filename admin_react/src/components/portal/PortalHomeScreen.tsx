import { motion } from "framer-motion";
import { Award, Globe, GraduationCap, PlayCircle, ShoppingBag, User } from "lucide-react";
import { usePortalAppInstallAction } from "@/components/portal/PortalAppInstallAction";
import { PortalFooter, PortalTrustStrip } from "@/components/portal/PortalChrome";
import { PortalActionList, type PortalAction } from "@/components/portal/PortalActionList";
import { SelfServiceHelpVideo } from "@/components/portal/SelfServiceHelpVideo";
import {
  SELF_SERVICE_HELP_VIDEO_TITLE,
  SELF_SERVICE_HELP_VIDEO_YOUTUBE_ID,
} from "@/lib/selfServiceHelpVideo";

type PortalHomeScreenProps = {
  primaryColor: string;
  onStudent: () => void;
  ctSiteHref: string;
  ctSiteExternal: boolean;
  onInstructor: () => void;
  onSponsor: () => void;
  showStoreLink?: boolean;
  onStore?: () => void;
  showTutorialsLink?: boolean;
  onTutorials?: () => void;
};

export function PortalHomeScreen({
  primaryColor,
  onStudent,
  ctSiteHref,
  ctSiteExternal,
  onInstructor,
  onSponsor,
  showStoreLink = false,
  onStore,
  showTutorialsLink = false,
  onTutorials,
}: PortalHomeScreenProps) {
  const { action: installAction, installDialog } = usePortalAppInstallAction();

  const actions: PortalAction[] = [
    {
      id: "student",
      icon: User,
      title: "Aluno",
      description: "Matrícula, diária avulsa e mensalidade.",
      onClick: onStudent,
      featured: true,
    },
    ...(showStoreLink && onStore
      ? [
          {
            id: "store",
            icon: ShoppingBag,
            title: "Loja do Unidade",
            description: "Produtos oficiais da academia — compre online com Pix ou dinheiro.",
            onClick: onStore,
          } satisfies PortalAction,
        ]
      : []),
    ...(showTutorialsLink && onTutorials
      ? [
          {
            id: "tutorials",
            icon: PlayCircle,
            title: "Tutoriais",
            description: "Vídeos da academia: técnicas, regras e orientações.",
            onClick: onTutorials,
          } satisfies PortalAction,
        ]
      : []),
    {
      id: "site",
      icon: Globe,
      title: "Site do Unidade",
      description: "Conheça a academia, modalidades, professores e fotos.",
      href: ctSiteHref,
      external: ctSiteExternal,
    },
    {
      id: "instructor",
      icon: GraduationCap,
      title: "Cadastrar-se como instrutor",
      description: "É professor? Envie sua ficha de cadastro para a academia.",
      onClick: onInstructor,
    },
    {
      id: "sponsor",
      icon: Award,
      title: "Seja patrocinador",
      description: "Apoie a academia e apareça no site, telão e fight cards.",
      onClick: onSponsor,
    },
    ...(installAction ? [installAction] : []),
  ];

  return (
    <motion.div
      key="home"
      initial={{ opacity: 0, y: 16 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0, y: -10 }}
      transition={{ duration: 0.35 }}
      className="flex flex-1 flex-col"
    >
      <div
        className="mb-6 overflow-hidden rounded-2xl border border-white/10 p-5 text-center"
        style={{
          background: `linear-gradient(155deg, ${primaryColor}24 0%, transparent 50%), hsl(var(--card) / 0.45)`,
        }}
      >
        <p className="text-[10px] font-bold uppercase tracking-[0.22em] text-muted-foreground">
          Bem-vindo
        </p>
        <p className="mt-2 text-lg font-bold leading-snug text-foreground">
          O que você precisa fazer hoje?
        </p>
        <p className="mx-auto mt-2 max-w-[280px] text-sm text-muted-foreground">
          Escolha uma opção abaixo. Tudo rápido, direto pelo celular.
        </p>
        <div className="mt-4">
          <PortalTrustStrip />
        </div>
      </div>

      <SelfServiceHelpVideo
        primaryColor={primaryColor}
        videoId={SELF_SERVICE_HELP_VIDEO_YOUTUBE_ID}
        title={SELF_SERVICE_HELP_VIDEO_TITLE}
      />

      <PortalActionList actions={actions} primaryColor={primaryColor} />

      {installDialog}

      <PortalFooter />
    </motion.div>
  );
}
