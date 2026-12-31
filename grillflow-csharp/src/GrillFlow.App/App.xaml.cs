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
        services.AddSingleton<BackupScheduler>();
        services.AddSingleton<CaixaStateService>();
        services.AddSingleton<CaixaOperationsService>();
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
        services.AddTransient<PrecosLoteViewModel>();
        services.AddTransient<OptionGroupsViewModel>();
        services.AddTransient<CanaisVendaViewModel>();
        services.AddTransient<AreasEntregaViewModel>();
        services.AddTransient<CuponsViewModel>();
        services.AddTransient<DadosLojaViewModel>();
        services.AddTransient<DadosFiscaisViewModel>();
        services.AddTransient<AcertoEntregadoresViewModel>();
        services.AddSingleton<DriverDetailsDialog>();
        services.AddTransient<AcertoGarconsViewModel>();
        services.AddTransient<CategoriasFinViewModel>();
        services.AddTransient<FornecedoresViewModel>();
        services.AddTransient<BankAccountsViewModel>();
        services.AddTransient<ContasViewModel>();
        services.AddTransient<LancamentosViewModel>();
        services.AddTransient<GruposIngredienteViewModel>();
        services.AddTransient<IngredientesViewModel>();
        services.AddTransient<FichaTecnicaViewModel>();
        services.AddTransient<NotasEntradaViewModel>();
        services.AddTransient<OrdemCompraViewModel>();
        services.AddTransient<MovimentacoesEstoqueViewModel>();
        services.AddTransient<FormasPagamentoViewModel>();
        services.AddTransient<CategoriasProdutoViewModel>();
        services.AddTransient<MetodosPagamentoViewModel>();
        services.AddTransient<FrentesCaixaViewModel>();
        services.AddTransient<RelatorioViewModel>();
        services.AddTransient<VendasPeriodoViewModel>();
        services.AddTransient<ItensVendidosViewModel>();
        services.AddTransient<VendasEntregaViewModel>();
        services.AddTransient<FluxoCaixaViewModel>();
        services.AddTransient<DreViewModel>();
        services.AddTransient<CuponsGeradosViewModel>();
        services.AddTransient<EntregadoresViewModel>();
        services.AddTransient<GarconsViewModel>();
        services.AddTransient<UsuariosViewModel>();
        services.AddTransient<UsuarioPermissoesViewModel>();
        services.AddTransient<MesasCadastroViewModel>();
        services.AddTransient<MotivosCancelamentoViewModel>();
        services.AddTransient<StatusVendaViewModel>();
        services.AddTransient<TurnosViewModel>();
        services.AddSingleton<WaiterDetailsDialog>();

        services.AddTransient<LoginView>();
        services.AddTransient<ChangePasswordView>();
        services.AddTransient<CommandCenterView>();
        services.AddTransient<MesasView>();
        services.AddTransient<CardapioView>();
        services.AddTransient<CaixaView>();
        services.AddTransient<ComandasView>();
        services.AddTransient<DeliveryView>();
        services.AddTransient<EquipeView>();
        services.AddTransient<UsuariosView>();
        services.AddTransient<UsuarioPermissoesView>();
        services.AddTransient<FinanceiroView>();
        services.AddTransient<EstoqueView>();
        services.AddTransient<FiadoView>();
        services.AddTransient<RetaguardaView>();
        services.AddTransient<PlansView>();
        services.AddTransient<SyncConflictsView>();
        services.AddTransient<SettingsView>();
        services.AddTransient<SupportView>();
        services.AddTransient<PrecosLoteView>();
        services.AddTransient<OptionGroupsView>();
        services.AddTransient<CanaisVendaView>();
        services.AddTransient<AreasEntregaView>();
        services.AddTransient<CuponsView>();
        services.AddTransient<DadosLojaView>();
        services.AddTransient<DadosFiscaisView>();
        services.AddTransient<AcertoEntregadoresView>();
        services.AddTransient<AcertoGarconsView>();
        services.AddTransient<CategoriasFinView>();
        services.AddTransient<FornecedoresView>();
        services.AddTransient<ContasView>();
        services.AddTransient<LancamentosView>();
        services.AddTransient<GruposIngredienteView>();
        services.AddTransient<IngredientesView>();
        services.AddTransient<FichaTecnicaView>();
        services.AddTransient<NotasEntradaView>();
        services.AddTransient<OrdemCompraView>();
        services.AddTransient<MovimentacoesEstoqueView>();
        services.AddTransient<FormasPagamentoView>();
        services.AddTransient<CategoriasProdutoView>();
        services.AddTransient<MetodosPagamentoView>();
        services.AddTransient<FrentesCaixaView>();
        services.AddTransient<RelatorioView>();
        services.AddTransient<VendasPeriodoView>();
        services.AddTransient<ItensVendidosView>();
        services.AddTransient<VendasEntregaView>();
        services.AddTransient<FluxoCaixaView>();
        services.AddTransient<DreView>();
        services.AddTransient<CuponsGeradosView>();
        services.AddTransient<EntregadoresView>();
        services.AddTransient<MesasCadastroView>();
        services.AddTransient<MotivosCancelamentoView>();
        services.AddTransient<StatusVendaView>();
        services.AddTransient<TurnosView>();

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
                sp.GetRequiredService<IDialogService>(),
                key => ResolveContent(sp, key));
        });

        services.AddSingleton<MainWindow>();
        services.AddSingleton<DesignTokensService>();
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

        // Antes de qualquer tela: os estilos usam StaticResource.
        var design = Services.GetRequiredService<DesignTokensService>();
        await design.LoadAndApplyAsync(
            branding.OrgSlug.Length > 0 && !string.Equals(branding.OrgSlug, "grillflow", StringComparison.OrdinalIgnoreCase));

        var auth = Services.GetRequiredService<Core.Services.AuthService>();
        Services.GetRequiredService<SyncEngine>().OperatorProvider =
            () => auth.Session.User?.Email ?? auth.Session.Context?.User?.Email;
        var orgSettings = Services.GetRequiredService<OrgSettingsService>();

        // Com PIN cadastrado neste PC, o PDV sempre abre na lista de operadores.
        if (auth.PinOperators.Count > 0) auth.Logout();

        // Com a sessão completa em disco, a tela abre já e a validação roda depois da janela.
        var validateLater = auth.Session.IsAuthenticated && auth.Session.Context != null;
        if (!validateLater)
        {
            await auth.TryRestoreAsync();
            if (auth.Session.IsAuthenticated) await orgSettings.RefreshAsync();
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
        if (design.BodyFont is { } font)
        {
            window.FontFamily = new System.Windows.Media.FontFamily($"{font}, Segoe UI");
        }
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

        if (validateLater) _ = ValidateSessionAsync(auth, orgSettings, shell, nav);

        WarnIfNotConfigured();
        WarnIfDatabaseWasCorrupted();
        Services.GetRequiredService<BackupScheduler>().Start();

        _ = Services.GetRequiredService<AppUpdateService>().StartAsync();
        Services.GetRequiredService<TelemetryService>().Start();
    }

    private static async Task ValidateSessionAsync(
        Core.Services.AuthService auth,
        OrgSettingsService orgSettings,
        ShellViewModel shell,
        INavigationService nav)
    {
        try
        {
            await auth.TryRestoreAsync();
            if (auth.Session.IsAuthenticated)
                await orgSettings.RefreshAsync();
            else if (nav.CurrentKey != "Login")
                shell.SignOut();
        }
        catch (Exception ex)
        {
            AppLog.Warn("Startup", "Validação da sessão em segundo plano falhou", ex);
        }
    }

    protected override void OnExit(ExitEventArgs e)
    {
        // Aplica a versão baixada, fora da pausa de sexta a domingo.
        Services?.GetService<AppUpdateService>()?.ApplyOnExit();
        base.OnExit(e);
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

    private void WarnIfDatabaseWasCorrupted()
    {
        var quarantined = Services.GetRequiredService<LocalDatabase>().QuarantinedPath;
        if (quarantined == null) return;

        var dialogs = Services.GetRequiredService<IDialogService>();
        _ = Dispatcher.BeginInvoke(() => dialogs.Info(
            "O banco local estava corrompido. O PDV criou um novo e guardou o antigo em:\n\n" +
            quarantined +
            "\n\nPara recuperar operações ainda não enviadas, um administrador deve restaurar um backup " +
            "em Configurações.",
            "Banco local corrompido"));
    }

    private static object? ResolveContent(IServiceProvider sp, string key) => key switch
    {
        "Login" => Bind(sp.GetRequiredService<LoginView>(), sp.GetRequiredService<LoginViewModel>()),
        "ChangePassword" => Bind(sp.GetRequiredService<ChangePasswordView>(), sp.GetRequiredService<ChangePasswordViewModel>()),
        "CommandCenter" => Bind(sp.GetRequiredService<CommandCenterView>(), sp.GetRequiredService<CommandCenterViewModel>()),
        "Mesas" => Bind(sp.GetRequiredService<MesasView>(), sp.GetRequiredService<MesasViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Produtos" => ResolveContent(sp, "Cardapio"),
        "Categorias" => Bind(sp.GetRequiredService<CategoriasProdutoView>(), sp.GetRequiredService<CategoriasProdutoViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Clientes" => ResolveContent(sp, "Delivery"),
        "Configuracoes" => ResolveContent(sp, "Retaguarda"),
        "Lancamentos" => Bind(sp.GetRequiredService<LancamentosView>(), sp.GetRequiredService<LancamentosViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Contas" => Bind(sp.GetRequiredService<ContasView>(), sp.GetRequiredService<ContasViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "FrentesCaixa" => Bind(sp.GetRequiredService<FrentesCaixaView>(), sp.GetRequiredService<FrentesCaixaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "MovEstoque" => Bind(sp.GetRequiredService<MovimentacoesEstoqueView>(), sp.GetRequiredService<MovimentacoesEstoqueViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "AcertoEntregadores" => Bind(sp.GetRequiredService<AcertoEntregadoresView>(), sp.GetRequiredService<AcertoEntregadoresViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "AcertoGarcons" => Bind(sp.GetRequiredService<AcertoGarconsView>(), sp.GetRequiredService<AcertoGarconsViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "CategoriasFin" => Bind(sp.GetRequiredService<CategoriasFinView>(), sp.GetRequiredService<CategoriasFinViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Fornecedores" => Bind(sp.GetRequiredService<FornecedoresView>(), sp.GetRequiredService<FornecedoresViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "FormasPagamento" => Bind(sp.GetRequiredService<FormasPagamentoView>(), sp.GetRequiredService<FormasPagamentoViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "MetodosPagamento" => Bind(sp.GetRequiredService<MetodosPagamentoView>(), sp.GetRequiredService<MetodosPagamentoViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "GruposIngrediente" => Bind(sp.GetRequiredService<GruposIngredienteView>(), sp.GetRequiredService<GruposIngredienteViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "FichaTecnica" => Bind(sp.GetRequiredService<FichaTecnicaView>(), sp.GetRequiredService<FichaTecnicaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Ingredientes" => Bind(sp.GetRequiredService<IngredientesView>(), sp.GetRequiredService<IngredientesViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "NotasEntrada" => Bind(sp.GetRequiredService<NotasEntradaView>(), sp.GetRequiredService<NotasEntradaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "OrdemCompra" => Bind(sp.GetRequiredService<OrdemCompraView>(), sp.GetRequiredService<OrdemCompraViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "RelVendasPeriodo" => Bind(sp.GetRequiredService<VendasPeriodoView>(), sp.GetRequiredService<VendasPeriodoViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "RelVendasPagamento" => Bind(sp.GetRequiredService<MetodosPagamentoView>(), sp.GetRequiredService<MetodosPagamentoViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "RelItensVendidos" => Bind(sp.GetRequiredService<ItensVendidosView>(), sp.GetRequiredService<ItensVendidosViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "RelDre" => Bind(sp.GetRequiredService<DreView>(), sp.GetRequiredService<DreViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "RelFluxoCaixa" => Bind(sp.GetRequiredService<FluxoCaixaView>(), sp.GetRequiredService<FluxoCaixaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "RelCupons" => Bind(sp.GetRequiredService<CuponsGeradosView>(), sp.GetRequiredService<CuponsGeradosViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "FranFaturamento" => Relatorio(sp, RelatorioKind.FranFaturamento),
        "FranCanais" => Relatorio(sp, RelatorioKind.FranCanais),
        "RelItensConsumidos" => Relatorio(sp, RelatorioKind.ItensConsumidos),
        "RelListaCompras" => Relatorio(sp, RelatorioKind.ListaCompras),
        "RelVendasEntrega" => Bind(sp.GetRequiredService<VendasEntregaView>(), sp.GetRequiredService<VendasEntregaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "RelPosicaoEstoque" => Relatorio(sp, RelatorioKind.PosicaoEstoque),
        "Variacoes" => Bind(sp.GetRequiredService<OptionGroupsView>(), sp.GetRequiredService<OptionGroupsViewModel>(),
            vm => { vm.Mode = GrillFlow.Core.Models.OptionGroup.VariationType; vm.LoadCommand.Execute(null); }),
        "Opcoes" => Bind(sp.GetRequiredService<OptionGroupsView>(), sp.GetRequiredService<OptionGroupsViewModel>(),
            vm => { vm.Mode = GrillFlow.Core.Models.OptionGroup.AddonType; vm.LoadCommand.Execute(null); }),
        "PrecosLote" => Bind(sp.GetRequiredService<PrecosLoteView>(), sp.GetRequiredService<PrecosLoteViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "AreasEntrega" => Bind(sp.GetRequiredService<AreasEntregaView>(), sp.GetRequiredService<AreasEntregaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "CanaisVenda" => Bind(sp.GetRequiredService<CanaisVendaView>(), sp.GetRequiredService<CanaisVendaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Cupons" => Bind(sp.GetRequiredService<CuponsView>(), sp.GetRequiredService<CuponsViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "DadosLoja" => Bind(sp.GetRequiredService<DadosLojaView>(), sp.GetRequiredService<DadosLojaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "DadosFiscais" => Bind(sp.GetRequiredService<DadosFiscaisView>(), sp.GetRequiredService<DadosFiscaisViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Entregadores" => Bind(sp.GetRequiredService<EntregadoresView>(), sp.GetRequiredService<EntregadoresViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Garcons" => Bind(sp.GetRequiredService<EquipeView>(), sp.GetRequiredService<GarconsViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "MesasCadastro" => Bind(sp.GetRequiredService<MesasCadastroView>(), sp.GetRequiredService<MesasCadastroViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "MotivosCancelamento" => Bind(sp.GetRequiredService<MotivosCancelamentoView>(), sp.GetRequiredService<MotivosCancelamentoViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "StatusVenda" => Bind(sp.GetRequiredService<StatusVendaView>(), sp.GetRequiredService<StatusVendaViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Turnos" => Bind(sp.GetRequiredService<TurnosView>(), sp.GetRequiredService<TurnosViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "Usuarios" => Bind(sp.GetRequiredService<UsuariosView>(), sp.GetRequiredService<UsuariosViewModel>(), vm => vm.LoadCommand.Execute(null)),
        "UsuarioPermissoes" => Bind(sp.GetRequiredService<UsuarioPermissoesView>(), sp.GetRequiredService<UsuarioPermissoesViewModel>(), vm => vm.LoadCommand.Execute(null)),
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

    private static FrameworkElement Relatorio(IServiceProvider sp, RelatorioKind kind) =>
        Bind(sp.GetRequiredService<RelatorioView>(), sp.GetRequiredService<RelatorioViewModel>(),
            vm => { vm.Configure(kind); vm.LoadCommand.Execute(null); });

    private static FrameworkElement Bind<TView, TVm>(TView view, TVm vm, Action<TVm>? init = null)
        where TView : FrameworkElement
    {
        view.DataContext = vm;
        init?.Invoke(vm);
        return view;
    }
}
