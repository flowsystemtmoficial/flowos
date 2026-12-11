using System.Windows;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.Views;

public partial class FitflowClientDialog : Window
{
    private readonly CancellationTokenSource _loading = new();
    public string? SelectedSlug { get; private set; }

    public FitflowClientDialog(FitflowClient[] clients, FitflowBackend backend)
    {
        InitializeComponent();
        Clients.ItemsSource = clients;
        Clients.Text = "fitflow";
        Loaded += async (_, _) => await LoadBackendAsync(clients, backend);
        Closed += (_, _) => _loading.Cancel();
    }

    private async Task LoadBackendAsync(FitflowClient[] localClients, FitflowBackend backend)
    {
        BackendStatus.Text = "Buscando academias no backend...";
        try
        {
            var remoteClients = await backend.LoadAsync(_loading.Token);
            if (_loading.IsCancellationRequested) return;
            var selectedSlug = Clients.Text;
            Clients.ItemsSource = remoteClients.Concat(localClients)
                .DistinctBy(client => client.Slug).OrderBy(client => client.Name).ToArray();
            Clients.Text = selectedSlug;
            BackendStatus.Text = $"{remoteClients.Length} academias ativas do backend. Configurações locais também disponíveis.";
        }
        catch (Exception ex) when (ex is System.Net.Http.HttpRequestException or OperationCanceledException
                                   or System.Text.Json.JsonException or KeyNotFoundException or InvalidOperationException)
        {
            if (_loading.IsCancellationRequested) return;
            BackendStatus.Text = "Não foi possível consultar o backend. Escolha uma academia local ou digite o slug cadastrado.";
        }
    }

    private void Confirm_Click(object sender, RoutedEventArgs e)
    {
        var slug = Clients.Text.Trim().ToLowerInvariant();
        if (!FitflowClients.IsValidSlug(slug))
        {
            Validation.Text = "Informe o slug usando letras, números, hífen ou sublinhado.";
            return;
        }
        SelectedSlug = slug;
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
