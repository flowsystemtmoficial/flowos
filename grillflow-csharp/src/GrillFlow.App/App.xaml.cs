using GrillFlow.Core.Logging;
using System.Net.Http;
using System.Windows;
using GrillFlow.App.Services;
using GrillFlow.App.ViewModels;
using GrillFlow.App.Views;
using GrillFlow.Core;
using GrillFlow.Core.Config;
using GrillFlow.Core.Telemetry;
using GrillFlow.Offline;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;

namespace GrillFlow.App;

public partial class App : Application
{
    internal IServiceProvider Services { get; private set; } = null!;

    protected override async void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);

        var config = new ConfigurationBuilder()
            .SetBasePath(AppContext.BaseDirectory)
            .AddJsonFile("appsettings.json", optional: true, reloadOnChange: true)
            .Build();

        var services = new ServiceCollection();
        services.AddSingleton<IConfiguration>(config);
        services.Configure<ApiOptions>(config.GetSection(ApiOptions.SectionName));
        services.Configure<OfflineOptions>(config.GetSection(OfflineOptions.SectionName));
        services.Configure<AppUpdateOptions>(config.GetSection(AppUpdateOptions.SectionName));
        services.AddGrillFlowCore();

        var offlinePath = config.GetSection(OfflineOptions.SectionName)["DatabasePath"] ?? "grillflow-local.db";
        services.AddGrillFlowOffline(offlinePath);

        services.AddSingleton<INavigationService, NavigationService>();
        services.AddSingleton<IDialogService, DialogService>();
        services.AddSingleton<AppUpdateService>();
        services.AddSingleton<TelemetryService>(sp =>
        {
            var convex = sp.GetRequiredService<GrillFlow.Core.Api.ConvexClient>();
            var sync = sp.GetRequiredService<SyncEngine>();
            var update = sp.GetRequiredService<AppUpdateService>();
            return new TelemetryService(
                (path, args, ct) => convex.MutationAsync(path, args, ct),
                new TelemetrySpool(TelemetrySpool.DefaultPath),
                () => sync.DeviceId,
                update.CurrentVersion);
        });
        services.AddSingleton<PrinterSettingsService>();
        services.AddSingleton<PrintService>();
        services.AddSingleton<PrintAgentService>();
        services.AddSingleton<SyncEngineAdapter>();
        services.AddSingleton<OrgSettingsService>();
        services.AddSingleton<UiPreferencesService>();
        services.AddSingleton<CaixaStateService>();
        services.AddSingleton<GrillFlow.Core.Services.NotificationCenter>(_ => new GrillFlow.Core.Services.NotificationCenter());
        services.AddSingleton<HeaderViewModel>();
        // Branding DEVE ser singleton: AddHttpClient<T> cria instância nova a cada resolve
        // e o LoadAsync se perdia (login via sem logo/vídeo/nome).
        services.AddHttpClient("GrillFlow.Branding");
        services.AddSingleton<BrandingService>(sp =>
        {
            var http = sp.GetRequiredService<IHttpClientFactory>().CreateClient("GrillFlow.Branding");
            return new BrandingService(
                http,
                sp.GetRequiredService<IOptions<ApiOptions>>(),
                sp.GetRequiredService<IConfiguration>());
        });

        services.AddTransient<LoginViewModel>();
        services.AddTransient<ChangePasswordViewModel>();
        services.AddTransient<CommandCenterViewModel>();
        services.AddTransient<MesasViewModel>();
        services.AddTransient<CardapioViewModel>();
        services.AddTransient<CaixaViewModel>();
        services.AddTransient<ComandasViewModel>();
        services.AddTransient<DeliveryViewModel>();
        services.AddTransient<EquipeViewModel>();
        services.AddTransient<FinanceiroViewModel>();
        services.AddTransient<EstoqueViewModel>();
        services.AddTransient<FiadoViewModel>();
        services.AddTransient<RetaguardaViewModel>();
        services.AddTransient<PlansViewModel>();
        services.AddTransient<SyncConflictsViewModel>();
        services.AddTransient<SettingsViewModel>();
        services.AddTransient<SupportViewModel>();

        services.AddTransient<LoginView>();
        services.AddTransient<ChangePasswordView>();
        services.AddTransient<CommandCenterView>();
        services.AddTransient<MesasView>();
        services.AddTransient<CardapioView>();
        services.AddTransient<CaixaView>();
        services.AddTransient<ComandasView>();
        services.AddTransient<DeliveryView>();
        services.AddTransient<EquipeView>();
        services.AddTransient<FinanceiroView>();
        services.AddTransient<EstoqueView>();
        services.AddTransient<FiadoView>();
        services.AddTransient<RetaguardaView>();
        services.AddTransient<PlansView>();
        services.AddTransient<SyncConflictsView>();
        services.AddTransient<SettingsView>();
        services.AddTransient<SupportView>();

        services.AddSingleton<ShellViewModel>(sp =>
        {
            var nav = sp.GetRequiredService<INavigationService>();
            return new ShellViewModel(
                sp.GetRequiredService<Core.Services.AuthService>(),
                nav,
                sp.GetRequiredService<SyncEngineAdapter>(),
                sp.GetRequiredService<BrandingService>(),
                sp.GetRequiredService<OrgSettingsService>(),
                sp.GetRequiredService<PrintAgentService>(),
                sp.GetRequiredService<HeaderViewModel>(),
                sp.GetRequiredService<UiPreferencesService>(),
                key => ResolveContent(sp, key));
        });

        services.AddSingleton<MainWindow>();
        Services = services.BuildServiceProvider();

        var branding = Services.GetRequiredService<BrandingService>();
        try
        {
            await branding.LoadAsync();
        }
        catch (Exception ex)
        {
            // branding opcional
            AppLog.Warn("Startup", "Branding não carregou", ex);
        }

        var auth = Services.GetRequiredService<Core.Services.AuthService>();
        await auth.TryRestoreAsync();

        var orgSettings = Services.GetRequiredService<OrgSettingsService>();
        if (auth.Session.IsAuthenticated)
        {
            await orgSettings.RefreshAsync();
        }

        var nav = Services.GetRequiredService<INavigationService>();
        if (auth.Session.IsAuthenticated)
        {
            nav.Navigate(Core.Services.GrillAccess.RouteAfterAuth(auth.Session));
        }
        else
        {
            nav.Navigate("Login");
        }

        var window = Services.GetRequiredService<MainWindow>();
        var shell = Services.GetRequiredService<ShellViewModel>();
        window.DataContext = shell;
        if (!string.IsNullOrWhiteSpace(branding.AppName))
        {
            window.Title = branding.AppName;
        }
        if (branding.LogoImage != null)
        {
            window.Icon = branding.LogoImage;
        }
        MainWindow = window;
        window.Show();

        WarnIfNotConfigured();

        _ = Services.GetRequiredService<AppUpdateService>().StartAsync();
        Services.GetRequiredService<TelemetryService>().Start();
    }

    private void WarnIfNotConfigured()
    {
        var problems = StartupCheck.Problems(Services.GetRequiredService<IOptions<ApiOptions>>().Value);
        if (problems.Count == 0) return;

        foreach (var problem in problems)
            AppLog.Warn("Startup", problem);

        // Fora do OnStartup para a janela principal aparecer antes do aviso.
        var dialogs = Services.GetRequiredService<IDialogService>();
        _ = Dispatcher.BeginInvoke(() => dialogs.Info(StartupCheck.UserMessage(problems), "Configuração incompleta"));
    }

    private static object? ResolveContent(IServiceProvider sp, string key) => key switch
    {
        "Login" => Bind(sp.GetRequiredService<LoginView>(), sp.GetRequiredService<LoginViewModel>()),
        "ChangePassword" => Bind(sp.GetRequiredService<ChangePasswordView>(), sp.GetRequiredService<ChangePasswordViewModel>()),
        "CommandCenter" => Bind(sp.GetRequiredService<CommandCenterView>(), sp.GetRequiredService<CommandCenterViewModel>()),
        "Mesas" => Bind(sp.GetRequiredService<MesasView>(), sp.GetRequiredService<MesasViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Cardapio" => Bind(sp.GetRequiredService<CardapioView>(), sp.GetRequiredService<CardapioViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Caixa" => Bind(sp.GetRequiredService<CaixaView>(), sp.GetRequiredService<CaixaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Comandas" => Bind(sp.GetRequiredService<ComandasView>(), sp.GetRequiredService<ComandasViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Delivery" => Bind(sp.GetRequiredService<DeliveryView>(), sp.GetRequiredService<DeliveryViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Equipe" => Bind(sp.GetRequiredService<EquipeView>(), sp.GetRequiredService<EquipeViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Financeiro" => Bind(sp.GetRequiredService<FinanceiroView>(), sp.GetRequiredService<FinanceiroViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Estoque" => Bind(sp.GetRequiredService<EstoqueView>(), sp.GetRequiredService<EstoqueViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Fiado" => Bind(sp.GetRequiredService<FiadoView>(), sp.GetRequiredService<FiadoViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Retaguarda" => Bind(sp.GetRequiredService<RetaguardaView>(), sp.GetRequiredService<RetaguardaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Plans" => Bind(sp.GetRequiredService<PlansView>(), sp.GetRequiredService<PlansViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "SyncConflicts" => Bind(sp.GetRequiredService<SyncConflictsView>(), sp.GetRequiredService<SyncConflictsViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Settings" => Bind(sp.GetRequiredService<SettingsView>(), sp.GetRequiredService<SettingsViewModel>()),
        "Support" => Bind(sp.GetRequiredService<SupportView>(), sp.GetRequiredService<SupportViewModel>()),
        _ => Bind(sp.GetRequiredService<CommandCenterView>(), sp.GetRequiredService<CommandCenterViewModel>()),
    };

    private static FrameworkElement Bind<TView, TVm>(TView view, TVm vm, Action<TVm>? init = null)
        where TView : FrameworkElement
    {
        view.DataContext = vm;
        init?.Invoke(vm);
        return view;
    }
}
