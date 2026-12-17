using System.Diagnostics;
using System.Windows;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.Views;

/// <summary>Escolha do cliente white-label (FitFlow: academia; ImobGrowth: corretor).</summary>
public partial class FitflowClientDialog : Window
{
    // Onde a marca do cliente do ImobGrowth (nome, logo, vídeo de login, tema, cores) é editada.
    private const string ImobClientsUrl =
        "https://triforce.vercel.app/alinhamento/operacao/infra-ia/imobgrowth/clientes";

    private readonly CancellationTokenSource _loading = new();
    private readonly string _product;
    private readonly string _noun;
    public string? SelectedSlug { get; private set; }

    public FitflowClientDialog(FitflowClient[] clients, FitflowBackend backend, string product = "fitflow")
    {
        InitializeComponent();
        _product = product;
        var imob = product == "imobgrowth";
        var grill = product == "grillflow-pdv";
        _noun = imob ? "clientes" : grill ? "restaurantes" : "academias";
        Title = imob ? "ImobGrowth — selecionar cliente"
            : grill ? "GrillFlow PDV — selecionar restaurante" : "FitFlow — selecionar academia";
        Heading.Text = imob ? "Qual cliente deseja rodar?"
            : grill ? "Qual restaurante deseja rodar?" : "Qual academia deseja rodar?";
        Hint.Text = imob
            ? "Escolha um cliente cadastrado ou deixe em branco para o app padrão ImobGrowth."
            : grill ? "Escolha um restaurante ou digite o slug cadastrado (ex.: braga)."
            : "Escolha uma academia ou digite o slug cadastrado.";
        EditBrand.Visibility = imob ? Visibility.Visible : Visibility.Collapsed;
        Clients.ItemsSource = clients;
        Clients.Text = imob ? "" : grill ? "" : "fitflow";
        Loaded += async (_, _) => await LoadBackendAsync(clients, backend);
        Closed += (_, _) => _loading.Cancel();
    }

    private async Task LoadBackendAsync(FitflowClient[] localClients, FitflowBackend backend)
    {
        BackendStatus.Text = $"Buscando {_noun} no backend...";
        try
        {
            var remoteClients = await backend.LoadAsync(_product == "grillflow-pdv" ? "grillflow" : _product, _loading.Token);
            if (_loading.IsCancellationRequested) return;
            var selectedSlug = Clients.Text;
            Clients.ItemsSource = remoteClients.Concat(localClients)
                .DistinctBy(client => client.Slug).OrderBy(client => client.Name).ToArray();
            Clients.Text = selectedSlug;
            BackendStatus.Text = $"{remoteClients.Length} {_noun} ativos do backend. Configurações locais também disponíveis.";
        }
        catch (Exception ex) when (ex is System.Net.Http.HttpRequestException or OperationCanceledException
                                   or System.Text.Json.JsonException or KeyNotFoundException or InvalidOperationException)
        {
            if (_loading.IsCancellationRequested) return;
            BackendStatus.Text = $"Não foi possível consultar o backend. Digite o slug cadastrado do cliente.";
        }
    }

    private void Confirm_Click(object sender, RoutedEventArgs e)
    {
        var slug = Clients.Text.Trim().ToLowerInvariant();
        // ImobGrowth aceita vazio (app padrão); FitFlow sempre exige o slug.
        if (_product == "imobgrowth" && slug.Length == 0)
        {
            SelectedSlug = "";
            DialogResult = true;
            return;
        }
        if (!FitflowClients.IsValidSlug(slug))
        {
            Validation.Text = "Informe o slug usando letras, números, hífen ou sublinhado.";
            return;
        }
        SelectedSlug = slug;
        DialogResult = true;
    }

    private void EditBrand_Click(object sender, RoutedEventArgs e)
    {
        try
        {
            Process.Start(new ProcessStartInfo { FileName = ImobClientsUrl, UseShellExecute = true });
            Validation.Text = "Abri o Triforce → ImobGrowth → Clientes. Edite a marca do cliente e salve; o app lê a configuração ao rodar.";
        }
        catch (Exception ex)
        {
            Validation.Text = $"Não foi possível abrir o navegador: {ex.Message}";
        }
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
