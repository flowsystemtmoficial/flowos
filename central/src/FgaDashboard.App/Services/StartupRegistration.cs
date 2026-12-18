using Microsoft.Win32;

namespace FgaDashboard.App.Services;

/// <summary>Inicia o FlowOS junto com o Windows (chave HKCU\...\Run do usuário atual; não exige admin).</summary>
public static class StartupRegistration
{
    private const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string ValueName = "FlowOSCentral";

    public static bool IsEnabled()
    {
        using var key = Registry.CurrentUser.OpenSubKey(RunKey);
        return key?.GetValue(ValueName) is string value && value.Length > 0;
    }

    /// <summary>Liga/desliga. Ao ligar, aponta para o executável que está rodando agora.</summary>
    public static void Set(bool enabled)
    {
        using var key = Registry.CurrentUser.CreateSubKey(RunKey);
        if (enabled)
        {
            var exe = Environment.ProcessPath;
            if (string.IsNullOrEmpty(exe) || !exe.EndsWith("FgaDashboard.exe", StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Abra o FlowOS pelo executável (FgaDashboard.exe) para ativar a inicialização com o Windows.");
            key.SetValue(ValueName, $"\"{exe}\"");
        }
        else key.DeleteValue(ValueName, throwOnMissingValue: false);
    }
}
