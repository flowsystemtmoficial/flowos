using System.Diagnostics;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Services;
using Microsoft.Extensions.Configuration;
using System.Windows.Media.Imaging;

namespace GrillFlow.App.ViewModels;

public enum LoginMode
{
    SignIn,
    ForgotEmail,
    ForgotCode,
}

public sealed partial class LoginViewModel : ViewModelBase
{
    private readonly AuthService _auth;
    private readonly INavigationService _nav;
    private readonly IDialogService _dialogs;
    private readonly BrandingService _branding;
    private readonly OrgSettingsService _orgSettings;
    private readonly IConfiguration _config;

    [ObservableProperty]
    private string login = "";

    [ObservableProperty]
    private string password = "";

    [ObservableProperty]
    private string appName = "GrillFlow";

    [ObservableProperty]
    private BitmapImage? logoImage;

    [ObservableProperty]
    private string? videoPath;

    [ObservableProperty]
    private bool isPasswordVisible;

    [ObservableProperty]
    private LoginMode mode = LoginMode.SignIn;

    [ObservableProperty]
    private string resetEmail = "";

    [ObservableProperty]
    private string resetCode = "";

    [ObservableProperty]
    private string newPassword = "";

    [ObservableProperty]
    private string confirmPassword = "";

    [ObservableProperty]
    private string? infoMessage;

    public LoginViewModel(
        AuthService auth,
        INavigationService nav,
        IDialogService dialogs,
        BrandingService branding,
        OrgSettingsService orgSettings,
        IConfiguration config)
    {
        _auth = auth;
        _nav = nav;
        _dialogs = dialogs;
        _branding = branding;
        _orgSettings = orgSettings;
        _config = config;
        ApplyBranding();
        _branding.Changed += ApplyBranding;
    }

    public bool IsSignIn => Mode == LoginMode.SignIn;
    public bool IsForgotEmail => Mode == LoginMode.ForgotEmail;
    public bool IsForgotCode => Mode == LoginMode.ForgotCode;

    partial void OnModeChanged(LoginMode value)
    {
        OnPropertyChanged(nameof(IsSignIn));
        OnPropertyChanged(nameof(IsForgotEmail));
        OnPropertyChanged(nameof(IsForgotCode));
    }

    private void ApplyBranding()
    {
        AppName = string.IsNullOrWhiteSpace(_branding.AppName) ? "GrillFlow" : _branding.AppName;
        LogoImage = _branding.LogoImage;
        VideoPath = _branding.LocalVideoPath;
        VideoPathChanged?.Invoke();
    }

    public event Action? VideoPathChanged;

    /// <summary>Pedido para a view focar o primeiro campo do painel atual.</summary>
    public event Action? FocusRequested;

    [RelayCommand]
    private async Task SubmitAsync()
    {
        InfoMessage = null;
        if (string.IsNullOrWhiteSpace(Login) || string.IsNullOrWhiteSpace(Password))
        {
            ErrorMessage = "Informe usuário/e-mail e senha.";
            return;
        }

        await RunBusyAsync(async () =>
        {
            var result = await _auth.LoginAsync(Login, Password);
            await _orgSettings.RefreshAsync();
            _nav.Navigate(GrillAccess.RouteAfterAuth(_auth.Session));
        });

        if (!string.IsNullOrWhiteSpace(ErrorMessage))
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ErrorMessage);
    }

    // ---- Esqueci a senha ----

    [RelayCommand]
    private void ShowForgot()
    {
        ErrorMessage = null;
        InfoMessage = null;
        if (string.IsNullOrWhiteSpace(ResetEmail) && Login.Contains('@'))
            ResetEmail = Login.Trim();
        Mode = LoginMode.ForgotEmail;
        FocusRequested?.Invoke();
    }

    [RelayCommand]
    private void BackToLogin()
    {
        ErrorMessage = null;
        InfoMessage = null;
        ResetCode = "";
        NewPassword = "";
        ConfirmPassword = "";
        Mode = LoginMode.SignIn;
        FocusRequested?.Invoke();
    }

    [RelayCommand]
    private async Task SendResetCodeAsync()
    {
        InfoMessage = null;
        var email = ResetEmail.Trim();
        if (!IsValidEmail(email))
        {
            ErrorMessage = "Informe um e-mail válido.";
            return;
        }

        var ok = false;
        await RunBusyAsync(async () =>
        {
            await _auth.RequestPasswordResetAsync(email);
            ok = true;
        });

        if (!ok) return;
        Mode = LoginMode.ForgotCode;
        InfoMessage = "Se o e-mail estiver cadastrado, enviamos um código de 6 dígitos. Ele vale por 15 minutos.";
        FocusRequested?.Invoke();
    }

    [RelayCommand]
    private async Task ConfirmResetAsync()
    {
        InfoMessage = null;
        var code = ResetCode.Trim();
        if (code.Length != 6 || !code.All(char.IsDigit))
        {
            ErrorMessage = "Informe o código de 6 dígitos recebido por e-mail.";
            return;
        }
        if (NewPassword.Length < 6)
        {
            ErrorMessage = "A nova senha deve ter no mínimo 6 caracteres.";
            return;
        }
        if (NewPassword != ConfirmPassword)
        {
            ErrorMessage = "As senhas não conferem.";
            return;
        }

        var ok = false;
        await RunBusyAsync(async () =>
        {
            await _auth.ResetPasswordAsync(ResetEmail, code, NewPassword);
            ok = true;
        });

        if (!ok) return;
        Login = ResetEmail.Trim();
        Password = "";
        ResetCode = "";
        NewPassword = "";
        ConfirmPassword = "";
        Mode = LoginMode.SignIn;
        InfoMessage = "Senha redefinida! Entre com a nova senha.";
        FocusRequested?.Invoke();
    }

    // ---- Suporte ----

    public bool HasSupport => !string.IsNullOrWhiteSpace(SupportNumber());

    private string SupportNumber() =>
        new string((_config["Support:Whatsapp"] ?? "").Where(char.IsDigit).ToArray());

    [RelayCommand]
    private void ContactSupport()
    {
        var number = SupportNumber();
        if (number.Length == 0)
        {
            _dialogs.Info(
                "O contato de suporte ainda não foi configurado neste computador.\nProcure o administrador do sistema.",
                "Suporte");
            return;
        }

        var version = typeof(LoginViewModel).Assembly.GetName().Version?.ToString(3) ?? "";
        var text = $"Olá! Preciso de ajuda com o GrillFlow ({AppName}), versão {version}.";
        var url = $"https://wa.me/{number}?text={Uri.EscapeDataString(text)}";
        try
        {
            Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
        }
        catch (Exception)
        {
            _dialogs.Info($"Não foi possível abrir o WhatsApp. Acesse:\n{url}", "Suporte");
        }
    }

    private static bool IsValidEmail(string email) =>
        email.Length >= 5 && email.Contains('@') && email.IndexOf('@') > 0 &&
        email.LastIndexOf('.') > email.IndexOf('@') + 1 && email.LastIndexOf('.') < email.Length - 1 &&
        !email.Contains(' ');
}
