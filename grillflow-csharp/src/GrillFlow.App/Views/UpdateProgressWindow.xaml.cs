using System.Windows;

namespace GrillFlow.App.Views;

public partial class UpdateProgressWindow : Window
{
    private readonly TaskCompletionSource<bool> _choice = new(
        TaskCreationOptions.RunContinuationsAsynchronously);

    public bool Accepted { get; private set; }

    public UpdateProgressWindow(string currentVersion, string newVersion, bool alreadyDownloaded = false)
    {
        InitializeComponent();
        TitleText.Text = alreadyDownloaded ? "Atualização pronta" : "Atualização disponível";
        MessageText.Text = alreadyDownloaded
            ? $"Versão instalada: {currentVersion}\nNova versão: {newVersion}\n\nO download já foi concluído. Reiniciar agora para aplicar?"
            : $"Versão instalada: {currentVersion}\nNova versão: {newVersion}\n\nDeseja baixar e instalar agora?";
        if (alreadyDownloaded)
            UpdateButton.Content = "Reiniciar e atualizar";

        Closed += (_, _) => _choice.TrySetResult(false);
    }

    public Task<bool> WaitForChoiceAsync() => _choice.Task;

    /// <summary>Modo automático: sem botões nem pergunta; mostra só que está atualizando.</summary>
    public void BeginAutomatic(string currentVersion, string newVersion)
    {
        Accepted = true;
        TitleText.Text = "Atualizando o PDV";
        MessageText.Text = $"Versão {currentVersion} → {newVersion}.\n\nAguarde: o aplicativo reinicia sozinho em instantes.";
        ButtonsPanel.Visibility = Visibility.Collapsed;
        ProgressBar.IsIndeterminate = true;
        ProgressBar.Visibility = Visibility.Visible;
        ProgressText.Visibility = Visibility.Collapsed;
        _choice.TrySetResult(true);
    }

    private void Update_Click(object sender, RoutedEventArgs e)
    {
        Accepted = true;
        LaterButton.IsEnabled = false;
        LaterButton.Visibility = Visibility.Collapsed;
        UpdateButton.IsEnabled = false;
        UpdateButton.Content = "Baixando…";
        ProgressBar.Visibility = Visibility.Visible;
        ProgressText.Visibility = Visibility.Visible;
        ProgressText.Text = "Preparando…";
        MessageText.Text = "Aguarde. Não feche o aplicativo.";
        _choice.TrySetResult(true);
    }

    private void Later_Click(object sender, RoutedEventArgs e)
    {
        Accepted = false;
        _choice.TrySetResult(false);
        Close();
    }

    private void Close_Click(object sender, RoutedEventArgs e) => Close();

    public void SetProgress(int percent)
    {
        percent = Math.Clamp(percent, 0, 100);
        ProgressBar.IsIndeterminate = false;
        ProgressBar.Value = percent;
        ProgressText.Text = $"Baixando atualização… {percent}%";
        UpdateButton.Content = "Baixando…";
    }

    public void SetApplying()
    {
        ProgressBar.IsIndeterminate = true;
        ProgressBar.Visibility = Visibility.Visible;
        ProgressText.Visibility = Visibility.Visible;
        ProgressText.Text = "Instalando e reiniciando…";
        UpdateButton.Content = "Aplicando…";
    }

    public void SetError(string message)
    {
        ProgressBar.Visibility = Visibility.Collapsed;
        ProgressText.Visibility = Visibility.Collapsed;
        ErrorText.Visibility = Visibility.Visible;
        ErrorText.Text = message;
        LaterButton.Visibility = Visibility.Collapsed;
        UpdateButton.Visibility = Visibility.Collapsed;
        CloseButton.Visibility = Visibility.Visible;
        CloseButton.IsEnabled = true;
        TitleText.Text = "Falha na atualização";
        Topmost = true;
    }
}
