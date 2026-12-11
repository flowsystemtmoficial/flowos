import { Redirect, useRoute } from "wouter";
import {
  SettingsLayout,
  ProfileSection,
  AdminSection,
  SecuritySection,
  IntegrationsSection,
} from "@/components/settings";
import {
  isSettingsSection,
  settingsRoutes,
  type SettingsSection,
} from "@/lib/settingsRoutes";

function SettingsContent({ section }: { section: SettingsSection }) {
  switch (section) {
    case "perfil":
      return <ProfileSection />;
    case "admin":
      return <AdminSection />;
    case "seguranca":
      return <SecuritySection />;
    case "integracoes":
      return <IntegrationsSection />;
  }
}

export default function Configuracoes() {
  const [, params] = useRoute("/configuracoes/:section");
  const sectionParam = params?.section ?? "";

  if (!sectionParam || !isSettingsSection(sectionParam)) {
    return <Redirect to={settingsRoutes.perfil} />;
  }

  return (
    <SettingsLayout activeSection={sectionParam}>
      <SettingsContent section={sectionParam} />
    </SettingsLayout>
  );
}
