using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using System.Windows;
using GrillFlow.App.Services;
using GrillFlow.Core.Config;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class SettingsViewModel : ViewModelBase
{
    private readonly AuthService _auth;
    private readonly INavigationService _nav;
    private readonly IDialogService _dialogs;
    private readonly BrandingService _branding;
    private readonly AppUpdateService _update;

    [ObservableProperty]
    private string email = "";

    [ObservableProperty]
    private string role = "";

    [ObservableProperty]
    private string org = "";

    [ObservableProperty]
    private bool canShowGestaoCards;

    // Versão do PDV e situação da atualização.
    [ObservableProperty]
    private string appVersion = "";

    [ObservableProperty]
    private string updateHeadline = "";

    [ObservableProperty]
    private string updateLastCheck = "";

    [ObservableProperty]
    private bool updateReady;

    [ObservableProperty]
    [NotifyCanExecuteChangedFor(nameof(CheckUpdatesCommand))]
    private bool isCheckingUpdate;

    public string UpdateFeedUrl => _update.FeedUrl;
    public string UpdateSchedule => _update.ScheduleText;

    public ObservableCollection<GestaoModuleCard> GestaoCards { get; } = new();

    public SettingsViewModel(
        AuthService auth,
        INavigationService nav,
        IDialogService dialogs,
        BrandingService branding,
        AppUpdateService update)
    {
        _auth = auth;
        _nav = nav;
        _dialogs = dialogs;
        _branding = branding;
        _update = update;
        ApplyUpdateStatus(update.Status);
        // O ViewModel é recriado a cada abertura da tela: ouvinte fraco para não prendê-lo na memória.
        var weak = new WeakReference<SettingsViewModel>(this);
        void Handler(AppUpdateStatus s)
        {
            if (weak.TryGetTarget(out var vm))
                Application.Current?.Dispatcher.InvokeAsync(() => vm.ApplyUpdateStatus(s));
            else
                update.StatusChanged -= Handler;
        }
        update.StatusChanged += Handler;
        Refresh();
        _ = AutoRefreshContextAsync();
    }

    public void Refresh()
    {
        Email = _auth.Session.User?.Email ?? _auth.Session.Context?.User?.Email ?? "";
        Role = _auth.Session.User?.Role ?? _auth.Session.Context?.User?.Role ?? "";
        Org = _auth.Session.Context?.Organization?.Name ?? _auth.Session.Context?.OrgSlug ?? "";
        RebuildGestaoCards();
    }

    private void RebuildGestaoCards()
    {
        GestaoCards.Clear();
        foreach (var def in AllGestaoModules())
        {
            if (!GrillAccess.CanAccessModule(Role, def.Key)) continue;
            GestaoCards.Add(def);
        }
        CanShowGestaoCards = GestaoCards.Count > 0;
    }

    private static string Cover(string fileName) =>
        $"/Assets/capas/grillflow/{fileName}";

    private static IEnumerable<GestaoModuleCard> AllGestaoModules() =>
    [
        new()
        {
            Key = "Cardapio", Eyebrow = "MENU", Title = "Cardápio",
            Subtitle = "Itens e categorias do menu",
            AccentHex = "#FFFF4500", Icon = "☰",
            CoverImage = Cover("cover_cardapio.jpg"),
        },
        new()
        {
            Key = "Equipe", Eyebrow = "PESSOAS", Title = "Equipe",
            Subtitle = "Garçons, caixa e cozinha",
            AccentHex = "#FFFFB300", Icon = "◎",
            CoverImage = Cover("equipe.png"),
        },
        new()
        {
            Key = "Financeiro", Eyebrow = "MÉTRICAS", Title = "Financeiro",
            Subtitle = "Receitas, despesas e KPIs",
            AccentHex = "#FF4CAF50", Icon = "₿",
            CoverImage = Cover("cover_financeiro.jpg"),
        },
        new()
        {
            Key = "Estoque", Eyebrow = "INVENTÁRIO", Title = "Estoque",
            Subtitle = "Ajustes e alertas de estoque",
            AccentHex = "#FF29B6F6", Icon = "▦",
            CoverImage = Cover("cover_preferencias.jpg"),
        },
        new()
        {
            Key = "Fiado", Eyebrow = "CRÉDITO", Title = "Fiado",
            Subtitle = "Contas a receber",
            AccentHex = "#FFAB47BC", Icon = "◈",
            CoverImage = Cover("cover_perfil.jpg"),
        },
        new()
        {
            Key = "Retaguarda", Eyebrow = "PDV", Title = "Retaguarda",
            Subtitle = "Config PDV e pagamentos",
            AccentHex = "#FFFF6A00", Icon = "⚙",
            CoverImage = Cover("cover_retaguarda.jpg"),
        },
        new()
        {
            Key = "SyncConflicts", Eyebrow = "SYNC", Title = "Conflitos de sync",
            Subtitle = "Fila offline e retries",
            AccentHex = "#FFE53935", Icon = "⟳",
            CoverImage = Cover("comandas.jpg"),
        },
        new()
        {
            Key = "Plans", Eyebrow = "ASSINATURA", Title = "Planos",
            Subtitle = "Assinatura e Pix",
            AccentHex = "#FFFFB300", Icon = "★",
            CoverImage = Cover("cover_planos.jpg"),
        },
        new()
        {
            Key = "Support", Eyebrow = "AJUDA", Title = "Suporte",
            Subtitle = "Canal de atendimento GrillFlow",
            AccentHex = "#FF90A4AE", Icon = "?",
            CoverImage = Cover("cover_suporte.jpg"),
        },
    ];

    private async Task AutoRefreshContextAsync()
    {
        try
        {
            await _auth.RefreshContextAsync();
            Refresh();
        }
        catch
        {
            // Mantém o contexto local se a rede falhar; UI já foi preenchida no construtor.
        }
    }

    private void ApplyUpdateStatus(AppUpdateStatus s)
    {
        AppVersion = s.CurrentVersion;
        UpdateHeadline = s.Headline;
        UpdateLastCheck = s.LastCheckText;
        UpdateReady = s.State == AppUpdateState.Ready;
        IsCheckingUpdate = s.IsBusy;
    }

    private bool CanCheckUpdates() => !IsCheckingUpdate && _update.Status.State != AppUpdateState.Unavailable;

    [RelayCommand(CanExecute = nameof(CanCheckUpdates))]
    private async Task CheckUpdatesAsync()
    {
        await _update.CheckNowAsync();
        ApplyUpdateStatus(_update.Status);
    }

    [RelayCommand]
    private void OpenModule(string key)
    {
        if (!GrillAccess.CanAccessModule(Role, key))
        {
            ErrorMessage = "Sem permissão para este módulo.";
            return;
        }
        _nav.Navigate(key);
    }

    [RelayCommand]
    private void PreviewConsumptionReceipt()
    {
        var store = string.IsNullOrWhiteSpace(_branding.AppName)
            ? (string.IsNullOrWhiteSpace(Org) ? "GrillFlow" : Org)
            : _branding.AppName;
        var receipt = PrintService.SampleConsumptionReceipt(store);
        _dialogs.ShowReceiptPreview(
            "Fechamento de mesa",
            ConsumptionReceiptFormatter.BuildLines(receipt));
    }

    [RelayCommand]
    private void PreviewKitchenTicket()
    {
        _dialogs.ShowReceiptPreview(
            "Ticket de cozinha",
            PrintService.SampleKitchenTicket());
    }
}
