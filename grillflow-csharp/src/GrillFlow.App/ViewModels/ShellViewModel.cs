using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Services;
using System.Windows.Media.Imaging;

namespace GrillFlow.App.ViewModels;

public sealed partial class ShellViewModel : ViewModelBase
{
    private readonly AuthService _auth;
    private readonly INavigationService _nav;
    private readonly SyncEngineAdapter _sync;
    private readonly BrandingService _branding;
    private readonly OrgSettingsService _orgSettings;
    private readonly PrintAgentService _printAgent;

    [ObservableProperty]
    private string title = "GrillFlow";

    [ObservableProperty]
    private string userDisplay = "";

    /// <summary>Foto do usuário logado; null = header mostra as iniciais.</summary>
    [ObservableProperty]
    private BitmapImage? userPhoto;

    private string? _userPhotoUrl;

    [ObservableProperty]
    private string currentModule = "Login";

    [ObservableProperty]
    private object? currentContent;

    [ObservableProperty]
    private BitmapImage? logoImage;

    [ObservableProperty]
    private bool isLoggedIn;

    [ObservableProperty]
    private bool passwordChangeRequired;

    private readonly UiPreferencesService _prefs;

    public HeaderViewModel Header { get; }

    /// <summary>Menu lateral recolhido só para ícones (preferência salva neste PC).</summary>
    [ObservableProperty]
    private bool isSidebarCollapsed;

    /// <summary>Header só aparece com operador logado e senha em dia.</summary>
    public bool ShowHeader => IsLoggedIn && !PasswordChangeRequired;

    partial void OnIsLoggedInChanged(bool value) => OnPropertyChanged(nameof(ShowHeader));

    partial void OnPasswordChangeRequiredChanged(bool value) => OnPropertyChanged(nameof(ShowHeader));

    [RelayCommand]
    private void ToggleSidebar()
    {
        IsSidebarCollapsed = !IsSidebarCollapsed;
        _prefs.SetSidebarCollapsed(IsSidebarCollapsed);
    }

    /// <summary>Gaveta lateral aberta pelo hambúrguer (Produtos / Opções da loja).</summary>
    [ObservableProperty]
    private bool isDrawerOpen;

    public ObservableCollection<NavGroup> DrawerGroups { get; } = new();

    [RelayCommand]
    private void ToggleDrawer() => IsDrawerOpen = ShowHeader && !IsDrawerOpen;

    [RelayCommand]
    private void CloseDrawer() => IsDrawerOpen = false;

    public ObservableCollection<NavItem> PrimaryNav { get; } = new();
    public ObservableCollection<NavItem> SecondaryNav { get; } = new();

    [ObservableProperty]
    private bool hasSecondaryNav;

    public bool DeliveryEnabled => _orgSettings.DeliveryEnabled;

    public ShellViewModel(
        AuthService auth,
        INavigationService nav,
        SyncEngineAdapter sync,
        BrandingService branding,
        OrgSettingsService orgSettings,
        PrintAgentService printAgent,
        HeaderViewModel header,
        UiPreferencesService prefs,
        IDialogService dialogs,
        Func<string, object?> contentFactory)
    {
        _dialogs = dialogs;
        Header = header;
        _prefs = prefs;
        IsSidebarCollapsed = prefs.Preferences.SidebarCollapsed;
        _auth = auth;
        _nav = nav;
        _sync = sync;
        _branding = branding;
        _orgSettings = orgSettings;
        _printAgent = printAgent;
        ContentFactory = contentFactory;
        _nav.Navigated += key =>
        {
            CurrentModule = key;
            IsLoggedIn = !string.Equals(key, "Login", StringComparison.OrdinalIgnoreCase);
            PasswordChangeRequired = GrillAccess.NeedsPasswordChange(_auth.Session) &&
                !string.Equals(key, "Login", StringComparison.OrdinalIgnoreCase);
            CurrentContent = ContentFactory(key);
            RefreshHeader();
            RebuildNav();
            Header.SetSession(ShowHeader);
            if (IsLoggedIn && !PasswordChangeRequired)
            {
                _sync.StartBackgroundSync();
                _printAgent.Start();
            }
            else
            {
                _printAgent.Stop();
            }
        };
        _branding.Changed += RefreshHeader;
        // O contexto (nome, foto) é renovado em segundo plano: atualiza o header na thread da UI.
        _auth.Session.Changed += () => System.Windows.Application.Current?.Dispatcher.BeginInvoke(RefreshHeader);
        _orgSettings.Changed += OnOrgSettingsChanged;
        _sync.QueueChanged += OnSyncQueueChanged;
        _auth.SessionExpired += OnSessionExpired;
        CurrentModule = _nav.CurrentKey;
        IsLoggedIn = !string.Equals(CurrentModule, "Login", StringComparison.OrdinalIgnoreCase);
        PasswordChangeRequired = GrillAccess.NeedsPasswordChange(_auth.Session) && IsLoggedIn;
        RefreshHeader();
        RebuildNav();
        CurrentContent = ContentFactory(_nav.CurrentKey);
        Header.SetSession(ShowHeader);
        if (IsLoggedIn && !PasswordChangeRequired)
        {
            _sync.StartBackgroundSync();
            _printAgent.Start();
        }
    }

    private void OnSessionExpired()
    {
        // BeginInvoke: a chamada recusada termina antes de trocar de tela.
        System.Windows.Application.Current?.Dispatcher.BeginInvoke(() =>
        {
            if (_auth.Session.IsAuthenticated || !IsLoggedIn) return;
            SignOut();
            if (CurrentContent is System.Windows.FrameworkElement { DataContext: LoginViewModel login })
                login.InfoMessage = "Sua sessão expirou. Entre novamente.";
        });
    }

    private void OnSyncQueueChanged()
    {
        var dispatcher = System.Windows.Application.Current?.Dispatcher;
        if (dispatcher == null || dispatcher.CheckAccess())
            RefreshSyncBadges();
        else
            dispatcher.Invoke(RefreshSyncBadges);
    }

    private void RefreshSyncBadges()
    {
        foreach (var item in SecondaryNav)
        {
            if (!string.Equals(item.Key, "Settings", StringComparison.OrdinalIgnoreCase)) continue;
            var failed = _sync.FailedCount;
            var pending = _sync.PendingCount;
            if (failed > 0)
            {
                item.HasBadge = true;
                item.BadgeText = failed > 9 ? "9+" : failed.ToString();
            }
            else if (pending > 0)
            {
                item.HasBadge = true;
                item.BadgeText = pending > 9 ? "9+" : pending.ToString();
            }
            else
            {
                item.HasBadge = false;
                item.BadgeText = null;
            }
        }
    }

    public Func<string, object?> ContentFactory { get; }

    private readonly IDialogService _dialogs;

    public bool CanOpenSettings => GrillAccess.CanAccessModule(_auth.Session, "Settings");

    public string LogoutLabel => _auth.PinOperators.Count > 0 ? "Trocar operador" : "Sair";

    public bool CanShowAdminModules =>
        GrillAccess.IsAdmin(_auth.Session.User?.Role ?? _auth.Session.Context?.User?.Role);

    private void OnOrgSettingsChanged()
    {
        RebuildNav();
        if (!_orgSettings.DeliveryEnabled &&
            string.Equals(CurrentModule, "Delivery", StringComparison.OrdinalIgnoreCase))
        {
            _nav.Navigate("CommandCenter");
        }
    }

    private void RebuildNav()
    {
        PrimaryNav.Clear();
        SecondaryNav.Clear();
        DrawerGroups.Clear();
        IsDrawerOpen = false;
        if (!IsLoggedIn) return;

        if (GrillAccess.NeedsPasswordChange(_auth.Session))
        {
            HasSecondaryNav = false;
            return;
        }

        var role = _auth.Session.User?.Role ?? _auth.Session.Context?.User?.Role;

        PrimaryNav.Add(new NavItem
        {
            Key = "CommandCenter",
            Label = "Início PDV",
            Icon = "⌂",
            IconImage = "pack://application:,,,/Assets/icons/dashboard.png",
            IsActive = CurrentModule == "CommandCenter",
        });

        foreach (var item in new NavItem[]
                 {
                     new() { Key = "Caixa", Label = "Caixa & Balcão", Icon = "▣", IconImage = "pack://application:,,,/Assets/icons/caixa.png", IsActive = CurrentModule == "Caixa" },
                     new() { Key = "Mesas", Label = "Mesas", Icon = "▦", IconImage = "pack://application:,,,/Assets/icons/garcom.png", IsActive = CurrentModule == "Mesas" },
                     new() { Key = "Comandas", Label = "Comandas", Icon = "☰", IconImage = "pack://application:,,,/Assets/icons/ticket.png", IsActive = CurrentModule == "Comandas" },
                     new() { Key = "Delivery", Label = "Delivery", Icon = "➤", IconImage = "pack://application:,,,/Assets/icons/delivery.png", IsActive = CurrentModule == "Delivery" },
                 })
        {
            if (item.Key == "Delivery" && !_orgSettings.DeliveryEnabled) continue;
            if (GrillAccess.CanAccessModule(_auth.Session, item.Key))
                PrimaryNav.Add(item);
        }

        // Sem item de Configurações no menu lateral (acessível pelo menu do perfil).
        HasSecondaryNav = false;
        RefreshSyncBadges();
        BuildDrawer(role);
    }

    private void BuildDrawer(string? role)
    {
        NavItem Item(string key, string label, string icon) =>
            new() { Key = key, Label = label, Icon = icon, IsActive = CurrentModule == key };

        var groups = new[]
        {
            new NavGroup
            {
                Title = "Produtos", Icon = "\uE7BF",
                Items =
                [
                    Item("Categorias", "Categorias", "\uE8FD"),
                    Item("Variacoes", "Variações & Tamanhos", "\uE9D9"),
                    Item("Opcoes", "Opções", "\uE713"),
                    Item("Produtos", "Produtos", "\uE719"),
                    Item("PrecosLote", "Produtos - Alteração de preços", "\uE8EF"),
                ],
            },
            new NavGroup
            {
                Title = "Loja", Icon = "\uE713",
                Items =
                [
                    Item("AreasEntrega", "Áreas de entrega", "\uE707"),
                    Item("CanaisVenda", "Canais de venda", "\uE8D4"),
                    Item("Clientes", "Clientes", "\uE716"),
                    Item("Configuracoes", "Configurações", "\uE713"),
                    Item("Cupons", "Cupons de desconto", "\uE8EF"),
                    Item("DadosLoja", "Dados da loja", "\uE80F"),
                    Item("DadosFiscais", "Dados fiscais", "\uE8A1"),
                    Item("Entregadores", "Entregadores", "\uE7EE"),
                    Item("Garcons", "Garçons", "\uE77B"),
                    Item("MesasCadastro", "Mesas", "\uE80F"),
                    Item("MotivosCancelamento", "Motivos de cancelamento", "\uE711"),
                    Item("StatusVenda", "Status da venda", "\uE73E"),
                    Item("Turnos", "Turnos", "\uE823"),
                    Item("Usuarios", "Usuários e permissões", "\uE72E"),
                ],
            },
            new NavGroup
            {
                Title = "Caixa", Icon = "\uE825",
                Items =
                [
                    Item("AcertoEntregadores", "Acerto de entregadores", "\uE7EE"),
                    Item("AcertoGarcons", "Acerto de garçons", "\uE77B"),
                    Item("Contas", "Contas", "\uE8C7"),
                    Item("CategoriasFin", "Categorias", "\uE8FD"),
                    Item("Lancamentos", "Lançamentos financeiros", "\uE9D9"),
                    Item("Fornecedores", "Fornecedores", "\uE716"),
                    Item("FrentesCaixa", "Frentes de caixas", "\uE825"),
                    Item("FormasPagamento", "Formas de pagamento", "\uE8C7"),
                    Item("MetodosPagamento", "Métodos de pagamento", "\uE8EF"),
                ],
            },
            new NavGroup
            {
                Title = "Estoque", Icon = "\uE7BF",
                Items =
                [
                    Item("GruposIngrediente", "Grupos de ingrediente", "\uE8FD"),
                    Item("MovEstoque", "Movimentações de estoque", "\uE8AB"),
                    Item("FichaTecnica", "Ficha técnica", "\uE8A5"),
                    Item("Ingredientes", "Ingredientes e Insumos", "\uE719"),
                    Item("NotasEntrada", "Notas de entrada", "\uE8A1"),
                    Item("OrdemCompra", "Ordem de compra", "\uE7BF"),
                ],
            },
            new NavGroup
            {
                Title = "Relatórios", Icon = "\uE9D9",
                Items =
                [
                    Item("RelCupons", "Cupons gerados", "\uE8EF"),
                    Item("RelDre", "DRE", "\uE9D9"),
                    Item("RelFluxoCaixa", "Fluxo de caixa", "\uE825"),
                    Item("RelItensConsumidos", "Itens consumidos", "\uE8AB"),
                    Item("RelItensVendidos", "Itens vendidos", "\uE719"),
                    Item("RelListaCompras", "Lista de compras", "\uE7BF"),
                    Item("RelPosicaoEstoque", "Posição de estoque", "\uE7BF"),
                    Item("RelVendasEntrega", "Vendas por área de entrega", "\uE707"),
                    Item("RelVendasPagamento", "Vendas por forma de pagamento", "\uE8C7"),
                    Item("RelVendasPeriodo", "Vendas por período", "\uE9D9"),
                ],
            },
            new NavGroup
            {
                Title = "Dashboard Franquia", Icon = "\uE9D9",
                Items =
                [
                    Item("FranFaturamento", "Faturamento", "\uE825"),
                    Item("FranCanais", "Canais", "\uE8D4"),
                ],
            },
        };

        foreach (var group in groups)
        {
            if (group.Title == "Dashboard Franquia" && !_orgSettings.IsFranchisor) continue;
            group.Items.RemoveAll(i => !GrillAccess.CanAccessModule(_auth.Session, i.Key) ||
                                       (i.Key == "Clientes" && !_orgSettings.DeliveryEnabled));
            if (group.Items.Count == 0) continue;
            // Estoque, Relatórios e Franquia começam recolhidos (a gaveta fica longa), exceto se a tela atual é de um deles.
            if (group.Title is "Estoque" or "Relatórios" or "Dashboard Franquia") group.IsExpanded = group.Items.Any(i => i.IsActive);
            DrawerGroups.Add(group);
        }
    }

    private void RefreshHeader()
    {
        OnPropertyChanged(nameof(LogoutLabel));
        OnPropertyChanged(nameof(CanOpenSettings));
        var ctx = _auth.Session.Context;
        var org = ctx?.Organization?.Name;
        var brand = _branding.AppName;
        Title = !string.IsNullOrWhiteSpace(org)
            ? org!
            : (!string.IsNullOrWhiteSpace(brand) ? brand : "GrillFlow");
        LogoImage = _branding.LogoImage;
        UserDisplay = GrillAccess.FormatDisplayName(
            ctx?.User?.Username ?? _auth.Session.User?.Email,
            _auth.Session.User?.Email ?? ctx?.User?.Email);
        _ = RefreshUserPhotoAsync(ctx?.User?.PhotoUrl);
    }

    private async Task RefreshUserPhotoAsync(string? url)
    {
        if (url == _userPhotoUrl && UserPhoto != null) return;
        _userPhotoUrl = url;
        UserPhoto = AvatarCache.Read(url); // disco: funciona sem internet
        if (UserPhoto != null) return;

        var downloaded = await AvatarCache.DownloadAsync(url);
        // Outro operador pode ter entrado durante o download.
        if (url == _userPhotoUrl) UserPhoto = downloaded;
    }

    private async Task<bool> CanLeaveScreenAsync() => _nav.LeaveGuard is not { } guard || await guard();

    [RelayCommand]
    private async Task NavigateAsync(string key)
    {
        IsDrawerOpen = false;
        if (GrillAccess.NeedsPasswordChange(_auth.Session) &&
            !string.Equals(key, "ChangePassword", StringComparison.OrdinalIgnoreCase) &&
            !string.Equals(key, "Login", StringComparison.OrdinalIgnoreCase))
        {
            ErrorMessage = "Altere a senha antes de continuar.";
            _nav.Navigate("ChangePassword");
            return;
        }
        var role = _auth.Session.User?.Role ?? _auth.Session.Context?.User?.Role;
        if (key is "Delivery" or "Clientes" && !_orgSettings.DeliveryEnabled)
        {
            ErrorMessage = "Delivery está desativado nas configurações.";
            return;
        }
        if (!GrillAccess.CanAccessModule(_auth.Session, key))
        {
            ErrorMessage = "Sem permissão para este módulo.";
            return;
        }
        if (!await CanLeaveScreenAsync()) return;
        _nav.Navigate(key);
    }

    [RelayCommand]
    private void CreatePin()
    {
        if (_dialogs.CreatePin(UserDisplay) is not { } pin) return;
        _auth.SetPin(pin);
        OnPropertyChanged(nameof(LogoutLabel));
    }

    [RelayCommand]
    private async Task LogoutAsync()
    {
        if (!await CanLeaveScreenAsync()) return;

        // Antes de trocar de operador, envia o que está na fila para sair no nome de quem fez.
        if (_sync.PendingCount > 0 && _auth.PinOperators.Count > 0)
        {
            try
            {
                await Task.WhenAny(_sync.SyncAsync(), Task.Delay(TimeSpan.FromSeconds(8)));
            }
            catch (Exception ex)
            {
                GrillFlow.Core.Logging.AppLog.Warn("Auth", "Sincronização antes da troca falhou", ex);
            }

            if (_sync.PendingCount > 0 && !_dialogs.Confirm(
                    $"Há {_sync.PendingCount} operação(ões) ainda não enviada(s). Elas sobem quando alguém com " +
                    "permissão de caixa estiver logado, no nome de quem fez.\n\nTrocar de operador mesmo assim?",
                    "Trocar operador"))
                return;
        }

        SignOut();
    }

    public void SignOut()
    {
        _printAgent.Stop();
        _sync.StopBackgroundSync();
        _auth.Logout();
        _nav.Navigate("Login");
    }
}
