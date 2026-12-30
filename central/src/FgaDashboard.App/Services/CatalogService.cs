using FgaDashboard.App.Models;

namespace FgaDashboard.App.Services;

/// <summary>
/// Catálogo de módulos/ações — porta MODULES de dashboard/server.js:34-120, adaptado pro Windows:
///   - "servidor" (deploy SSH/rsync pra VPS) removido: CLAUDE.md proíbe deploy manual, é 100% CI.
///   - Ações "linux" removidas: não dá pra cross-compilar Flutter Linux a partir de host Windows.
///   - Ações white-label (wl-*, emulate, wl-velopack, velopack-publish) ficam no catálogo com
///     Phase=2 (desabilitadas) — dependem de portar frontend/build_client.sh, fase seguinte.
/// </summary>
public static class CatalogService
{
    private static ActionDef Act(string key, string label, string[]? device = null, bool danger = false, int phase = 1)
        => new() { Key = key, Label = label, DeviceOptions = device, Danger = danger, Phase = phase };

    public static readonly ModuleDef[] Modules =
    [
        new ModuleDef
        {
            Key = "barber",
            Logo = "assets/logos/agendaos/logo-agendaos.png",
            Label = "Agenda OS",
            Icon = "📅",
            Description = "Agendamentos e gestão de barbearias",
            Accent = "#B8A5E8",
            Resources = ["frontend"],
            Actions =
            [
                Act("run", "Iniciar frontend", device: ["web", "webserver", "wifi", "mobile", "windows"]),
                Act("deploy", "Build + deploy (Vercel)"),
                Act("deploy-only", "Deploy rápido (sem rebuild)"),
                Act("apk", "Gerar APK local"),
                Act("apk-fast", "APK rápido (celular USB)"),
                Act("apk-publish", "Gerar APK e publicar → /baixar + OTA"),
                Act("wl-apk", "APK white label → /baixar + OTA", phase: 2),
                Act("emulate", "Emular white label", device: ["web", "mobile"], phase: 2),
            ],
        },
        new ModuleDef
        {
            Key = "tracker",
            Logo = "assets/logos/sentinelagps/icon_tracker_final.png",
            Label = "SentinelaGPS",
            Icon = "🛰️",
            Description = "Rastreamento e gestão de veículos",
            Accent = "#86BEE8",
            Resources = ["frontend"],
            Actions =
            [
                Act("run", "Iniciar frontend", device: ["web", "webserver", "wifi", "mobile", "windows"]),
                Act("deploy", "Build + deploy (Vercel)"),
                Act("deploy-only", "Deploy rápido (sem rebuild)"),
                Act("apk", "Gerar APK local"),
                Act("apk-fast", "APK rápido (celular USB)"),
                Act("apk-publish", "Gerar APK e publicar → /baixar + OTA"),
                Act("aab", "Build AAB (Play Store)"),
                Act("windows", "Build executável Windows"),
            ],
        },
        new ModuleDef
        {
            Key = "grillflow",
            Logo = "assets/logos/grillflow/grillflow.png",
            Infra = InfraGroups.GrowthRestaurante,
            Label = "GrillFlow",
            Icon = "🍔",
            Description = "Pedidos, mesas e operação do restaurante",
            Accent = "#F3AD7C",
            Resources = ["frontend"],
            Actions =
            [
                Act("run", "Iniciar frontend", device: ["web", "webserver", "wifi", "mobile", "windows"]),
                Act("deploy", "Build + deploy (Vercel)"),
                Act("deploy-only", "Deploy rápido (sem rebuild)"),
                Act("apk", "Gerar APK local"),
                Act("apk-fast", "APK rápido (celular USB)"),
                Act("apk-publish", "Gerar APK e publicar → /baixar + OTA"),
                Act("wl-apk", "APK white label → /baixar + OTA", phase: 2),
                Act("emulate", "Emular white label", device: ["web", "mobile"], phase: 2),
                Act("windows", "Build executável Windows"),
                Act("wl-windows", "Executável white label (Windows)", phase: 2),
                Act("wl-velopack", "Windows + Velopack (release completo)", danger: true, phase: 2),
                Act("velopack-publish", "Só publicar Release já empacotado", phase: 2),
            ],
        },
        new ModuleDef
        {
            Key = "grillflow-pdv",
            Logo = "assets/logos/grillflow/grillflow.png",
            Infra = InfraGroups.GrowthRestaurante,
            Label = "GrillFlow PDV",
            Icon = "🖨️",
            Description = "PDV desktop Windows (grillflow-csharp)",
            Accent = "#F3AD7C",
            Resources = ["grillflow-pdv"],
            Actions =
            [
                Act("run", "Rodar PDV (escolher restaurante)"),
                Act("publish", "Gerar pasta portátil (publish)"),
                Act("pack", "Gerar instalador (Velopack)"),
                Act("upload", "Enviar update para a API", danger: true),
                Act("test", "Rodar testes (dotnet test)"),
            ],
        },
        new ModuleDef
        {
            Key = "admin",
            Logo = "assets/logos/FGA OS/triforce-pwa-icon.png",
            Label = "FGA Admin",
            Icon = "🏢",
            Description = "Administração do ecossistema FlowOS",
            Resources = ["frontend"],
            Actions =
            [
                Act("run", "Iniciar frontend", device: ["web", "webserver", "wifi", "mobile", "windows"]),
                Act("deploy", "Build + deploy (Vercel)"),
                Act("deploy-only", "Deploy rápido (sem rebuild)"),
                Act("apk", "Gerar APK local"),
                Act("apk-fast", "APK rápido (celular USB)"),
                Act("apk-publish", "Gerar APK e publicar → /baixar + OTA"),
                Act("windows", "Build executável Windows"),
            ],
        },
        new ModuleDef
        {
            Key = "fitflow",
            Logo = "assets/images/logo-atualizada.png",
            Label = "FitFlow",
            Icon = "🏋️",
            Description = "Academias e aplicativos white-label",
            Accent = "#E3C47D",
            Resources = ["frontend"],
            Actions =
            [
                Act("run", "Iniciar frontend", device: ["web", "webserver", "wifi", "mobile", "windows"]),
                Act("deploy", "Build + deploy (Vercel)"),
                Act("deploy-only", "Deploy rápido (sem rebuild)"),
                Act("apk", "Gerar APK local"),
                Act("apk-fast", "APK rápido (celular USB)"),
                Act("apk-publish", "Gerar APK e publicar → /baixar + OTA"),
                Act("apk-cloud", "Build APK na Nuvem (GitHub Actions)"),
                Act("cloud-builds", "Acompanhar builds na nuvem"),
                Act("wl-apk", "APK white label → /baixar + OTA"),
                Act("emulate", "Emular white label", device: ["web", "mobile"]),
                Act("aab", "Build AAB (Play Store)"),
                Act("windows", "Build executável Windows"),
                Act("wl-windows", "Executável white label (Windows)", phase: 2),
            ],
        },
        new ModuleDef
        {
            Key = "autoflow",
            Label = "AutoFlow",
            Icon = "🚗",
            Description = "Estoque e vendas de veículos",
            Accent = "#85C5B8",
            Resources = ["frontend"],
            Actions =
            [
                Act("run", "Iniciar frontend", device: ["web", "webserver", "wifi", "mobile", "windows"]),
                Act("apk", "Gerar APK local"),
                Act("apk-fast", "APK rápido (celular USB)"),
                Act("windows", "Build executável Windows"),
                // Publicação Android e Vercel ainda não configurada neste módulo.
            ],
        },
        new ModuleDef
        {
            Key = "alinhamento",
            Logo = "assets/logos/FGA OS/triforce-pwa-icon.png",
            Label = "Triforce",
            Icon = "✨",
            Description = "Planejamento e organização pessoal",
            Accent = "#C7AFE0",
            Resources = ["frontend"],
            Actions =
            [
                Act("run", "Iniciar frontend", device: ["web", "webserver", "wifi", "mobile", "windows"]),
                Act("apk", "Gerar APK local"),
                Act("apk-fast", "APK rápido (celular USB)"),
                Act("windows", "Build executável Windows"),
                Act("deploy", "Deploy Vercel (completo)"),
                Act("deploy-only", "Deploy rápido Vercel"),
            ],
        },
        new ModuleDef
        {
            Key = "conectaplay",
            Label = "ConectaPlay",
            Icon = "🎬",
            Description = "Streaming (MVP em modo demo)",
            Resources = ["conectaplay"],
            Actions =
            [
                Act("run", "Iniciar frontend", device: ["web", "webserver", "wifi", "mobile"]),
                Act("apk", "Gerar APK local"),
                Act("apk-fast", "APK rápido (celular USB)"),
            ],
        },
        new ModuleDef
        {
            Key = "imobgrowth",
            Infra = InfraGroups.ImobGrowth,
            Label = "ImobGrowth",
            Icon = "🏠",
            Description = "Apps white-label para corretores (imóveis e leads)",
            Accent = "#0EA5E9",
            Resources = ["frontend"],
            Actions =
            [
                // run/apk/apk-fast/apk-cloud perguntam o cliente (vazio = app padrão); a marca vem do backend.
                Act("run", "Iniciar frontend (white label)", device: ["web", "webserver", "wifi", "mobile", "windows"]),
                Act("web", "Abrir versão web (Next.js)"),
                Act("apk", "Gerar APK local (white label)"),
                Act("apk-fast", "APK rápido (celular USB)"),
                Act("apk-cloud", "Build APK na Nuvem (GitHub Actions)"),
                Act("cloud-builds", "Acompanhar builds na nuvem"),
                Act("windows", "Build executável Windows"),
            ],
        },
        new ModuleDef
        {
            Key = "bioflow",
            Label = "BioFlow",
            Icon = "📡",
            Description = "BioSites rápidos e gestão de plaquinhas NFC",
            Accent = "#8B5CF6",
            Resources = ["frontend"],
            Actions =
            [
                Act("run", "Iniciar frontend", device: ["web", "webserver", "wifi", "mobile", "windows"]),
                Act("apk", "Gerar APK local"),
                Act("apk-fast", "APK rápido (celular USB)"),
                Act("windows", "Build executável Windows"),
            ],
        },
        new ModuleDef
        {
            Key = "pagina",
            Label = "Site (Next.js)",
            Icon = "🌐",
            Description = "Site e páginas públicas",
            Resources = ["pagina"],
            Actions =
            [
                Act("dev", "Dev server"),
                Act("dev-clean", "Dev server (limpar .next)"),
                Act("deploy", "Deploy Vercel"),
            ],
        },
        new ModuleDef
        {
            Key = "servidor",
            Label = "Backend & VPS",
            Icon = "🖥️",
            Description = "Desenvolvimento da API local",
            Resources = ["servidor"],
            Actions =
            [
                // Só desenvolvimento local (node --watch). Deploy da VPS é 100% GitHub Actions.
                Act("dev", "Rodar backend local (npm run dev)"),
                Act("install", "Instalar dependências (npm install)"),
                Act("vps-health", "Checar saúde da VPS (api.fgaos.com.br)"),
                Act("git-push-ci", "Publicar Backend (git push → CI)", danger: true),
            ],
        },
        new ModuleDef
        {
            Key = "tools",
            Label = "Ferramentas Flutter & Git",
            Icon = "🧰",
            Description = "Dependências, análise e limpeza",
            Resources = ["frontend"],
            Actions =
            [
                Act("pub-get", "flutter pub get"),
                Act("analyze", "flutter analyze"),
                Act("clean", "Limpar cache (clean + pub get)"),
                Act("clean-runs", "Limpar workspaces temporários (flutter-runs)"),
                Act("git-status", "Ver status do Git (alterações locais)"),
            ],
        },
        new ModuleDef
        {
            Key = "all",
            Label = "Deploy tudo",
            Icon = "🚀",
            Description = "Publicar todos os sites e aplicativos web",
            Resources = ["frontend", "pagina"],
            Actions =
            [
                Act("deploy", "Todos os PWAs/Vercel + página (sem VPS)", danger: true),
            ],
        },
    ];

    public static ModuleDef? Find(string moduleKey) => Modules.FirstOrDefault(m => m.Key == moduleKey);

    public static ActionDef? FindAction(string moduleKey, string actionKey)
        => Find(moduleKey)?.Actions.FirstOrDefault(a => a.Key == actionKey);
}
