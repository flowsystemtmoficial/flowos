using System.Net.Http;
using System.Windows;
using FgaDashboard.App.Services;
using FgaDashboard.App.Services.Actions;
using FgaDashboard.App.ViewModels;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace FgaDashboard.App;

public partial class App : Application
{
    internal IServiceProvider Services { get; private set; } = null!;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);

        var config = new ConfigurationBuilder()
            .SetBasePath(AppContext.BaseDirectory)
            .AddJsonFile("appsettings.json", optional: true, reloadOnChange: false)
            .Build();

        var services = new ServiceCollection();
        services.AddSingleton<IConfiguration>(config);
        services.AddSingleton<AppPaths>();
        services.AddSingleton<HistoryStore>();
        services.AddSingleton<SettingsStore>();
        services.AddSingleton<ProcessJobRunner>();
        services.AddSingleton<IUiDialogService, UiDialogService>();
        services.AddSingleton<FlutterActions>();
        services.AddSingleton<VercelActions>();
        services.AddSingleton<ServerActions>();
        services.AddSingleton<CloudBuildActions>();
        services.AddSingleton<ActionDispatcher>();
        services.AddHttpClient<PublishService>();
        services.AddHttpClient<FitflowBackend>(http => http.Timeout = TimeSpan.FromSeconds(15));
        services.AddHttpClient<PublishedAppsService>(http => http.Timeout = TimeSpan.FromSeconds(15));
        services.AddSingleton<ShellViewModel>();
        services.AddSingleton<MainWindow>();

        Services = services.BuildServiceProvider();

        try
        {
            var window = Services.GetRequiredService<MainWindow>();
            MainWindow = window;
            window.Show();
            StartupLog.Write("Janela principal aberta.");

            // Servidores Dart que sobraram de uma execução anterior ficam presos na porta fixa do produto.
            _ = Task.Run(() =>
            {
                var ports = ModuleConfig.All.Keys.Select(FlutterRunWorkspace.WebPort);
                foreach (var orphan in PortInspector.CleanOrphans(ports))
                    StartupLog.Write($"Servidor órfão encerrado: {orphan.ProcessName} (PID {orphan.Pid}) na porta {orphan.Port}.");
            });
        }
        catch (Exception ex)
        {
            StartupLog.Write(ex.ToString());
            MessageBox.Show(
                $"Falha ao iniciar a janela principal:\n\n{ex}",
                "FGA OS Dashboard", MessageBoxButton.OK, MessageBoxImage.Error);
            Shutdown(1);
        }
    }
}
