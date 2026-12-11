using System.Text;
using System.Windows;
using Velopack;
using FgaDashboard.App.Services;

namespace FgaDashboard.App;

public static class Program
{
    [STAThread]
    public static void Main(string[] args)
    {
        try
        {
            StartupLog.Write("Iniciando dashboard.");
            AppDomain.CurrentDomain.UnhandledException += (_, e) => StartupLog.Write(e.ExceptionObject.ToString() ?? "Erro não tratado.");
            Encoding.RegisterProvider(CodePagesEncodingProvider.Instance);
            // Velopack pode falhar com pacotes parciais; não deve impedir o app de abrir.
            try
            {
                VelopackApp.Build().Run();
            }
            catch
            {
                // ignora bootstrap de update
            }

            var app = new App();
            app.DispatcherUnhandledException += (_, e) => StartupLog.Write(e.Exception.ToString());
            app.InitializeComponent();
            app.Run();
        }
        catch (Exception ex)
        {
            StartupLog.Write(ex.ToString());
            MessageBox.Show(
                "Falha ao iniciar o FGA OS Dashboard:\n\n" + ex,
                "FGA OS Dashboard",
                MessageBoxButton.OK,
                MessageBoxImage.Error);
        }
    }
}
