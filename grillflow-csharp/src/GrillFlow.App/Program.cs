using GrillFlow.Core.Logging;
using System.Text;
using System.Windows;
using Velopack;

namespace GrillFlow.App;

public static class Program
{
    [STAThread]
    public static void Main(string[] args)
    {
        Encoding.RegisterProvider(CodePagesEncodingProvider.Instance);

        try
        {
            // Velopack pode falhar com pacotes parciais; não deve impedir o app de abrir.
            try
            {
                // Quem aplica é o AppUpdateService, que respeita a pausa de sexta a domingo.
                VelopackApp.Build().SetAutoApplyOnStartup(false).Run();
            }
            catch (Exception ex)
            {
                AppLog.Warn("Startup", "Bootstrap do Velopack falhou", ex);
            }

            var app = new App();
            app.InitializeComponent();
            app.Run();
        }
        catch (Exception ex)
        {
            AppLog.Error("Startup", "Falha fatal ao iniciar", ex);
            MessageBox.Show(
                "Falha ao iniciar o GrillFlow:\n\n" + ex.Message,
                "GrillFlow",
                MessageBoxButton.OK,
                MessageBoxImage.Error);
        }
    }
}
