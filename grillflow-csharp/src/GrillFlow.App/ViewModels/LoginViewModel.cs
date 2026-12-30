using System.Diagnostics;
using System.Net.NetworkInformation;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Api;
using GrillFlow.Core.Services;
using GrillFlow.Offline;
using Microsoft.Extensions.Configuration;
using System.Windows.Media.Imaging;

namespace GrillFlow.App.ViewModels;

public enum LoginMode
{
    SignIn,
    ForgotEmail,
    ForgotCode,
    Operators,
    Pin,
}

/// <summary>Operador na tela de entrada: foto quando houver, senão as iniciais.</summary>
public sealed partial class OperatorCard : ObservableObject
{
    private readonly string? _photoUrl;

    public OperatorCard(PinOperator op)
    {
        Login = op.Login;
        Name = op.Name;
        Initials = string.Concat(op.Name.Split(' ', StringSplitOptions.RemoveEmptyEntries)
            .Take(2)
            .Select(part => char.ToUpperInvariant(part[0])));
        _photoUrl = op.PhotoUrl;
        Photo = AvatarCache.Read(_photoUrl);
    }

    public string Login { get; }
    public string Name { get; }
    public string Initials { get; }

    [ObservableProperty]
    private BitmapImage? photo;

    public async Task RefreshPhotoAsync()
    {
        if (Photo != null) return;
        Photo = await AvatarCache.DownloadAsync(_photoUrl);
    }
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

    [ObservableProperty]
    private IReadOnlyList<OperatorCard> operators = [];

    [ObservableProperty]
    private OperatorCard? selectedOperator;

    [ObservableProperty]
    private string pin = "";

    public LoginViewModel(
        AuthService auth,
        INavigationService nav,
        IDialogService dialogs,
        BrandingService branding,
        OrgSettingsService orgSettings,
        IConfiguration config,
        AppUpdateService update)
    {
        VersionLabel = update.CurrentVersion() is { } installed ? $"Versão {installed}" : "";
        _auth = auth;
        _nav = nav;
        _dialogs = dialogs;
        _branding = branding;
        _orgSettings = orgSettings;
        _config = config;
        ApplyBranding();
        _branding.Changed += ApplyBranding;
        LoadOperators();
        if (HasOperators) Mode = LoginMode.Operators;
    }

    public string VersionLabel { get; }

    public bool IsSignIn => Mode == LoginMode.SignIn;
    public bool IsForgotEmail => Mode == LoginMode.ForgotEmail;
    public bool IsForgotCode => Mode == LoginMode.ForgotCode;
    public bool IsOperators => Mode == LoginMode.Operators;
    public bool IsPin => Mode == LoginMode.Pin;
    public bool HasOperators => Operators.Count > 0;
    public bool CanPickOperator => IsSignIn && HasOperators;
    public string PinMask => string.Join(' ', Enumerable.Repeat("●", Pin.Length));

    partial void OnPinChanged(string value) => OnPropertyChanged(nameof(PinMask));

    partial void OnModeChanged(LoginMode value)
    {
        OnPropertyChanged(nameof(IsSignIn));
        OnPropertyChanged(nameof(IsForgotEmail));
        OnPropertyChanged(nameof(IsForgotCode));
        OnPropertyChanged(nameof(IsOperators));
        OnPropertyChanged(nameof(IsPin));
        OnPropertyChanged(nameof(CanPickOperator));
    }

    private void ApplyBranding()
    {
        AppName = string.IsNullOrWhiteSpace(_branding.AppName) ? "GrillFlow" : _branding.AppName;
        LogoImage = _branding.LogoImage;
        OnPropertyChanged(nameof(SupportLabel));
        OnPropertyChanged(nameof(SupportAction));
        // Só reinicia o vídeo quando o arquivo muda (a marca é atualizada em segundo plano).
        if (VideoPath == _branding.LocalVideoPath) return;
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

        var wrongPassword = false;
        await RunBusyAsync(async () =>
        {
            try
            {
                await SignInAsync();
            }
            catch (ConvexApiException ex) when (ex.StatusCode == 401)
            {
                wrongPassword = true;
                throw new ConvexApiException("Usuário ou senha incorretos.", 401);
            }

            // Não segura a entrada se a rede estiver lenta: a tela se atualiza quando a resposta chegar.
            await Task.WhenAny(_orgSettings.RefreshAsync(), Task.Delay(TimeSpan.FromSeconds(3)));
            OfferPin();
            _nav.Navigate(GrillAccess.RouteAfterAuth(_auth.Session));
        });

        if (wrongPassword)
        {
            // Mantém o usuário; limpa só a senha e devolve o foco para ela.
            Password = "";
            FocusRequested?.Invoke();
        }
    }

    private async Task SignInAsync()
    {
        try
        {
            await _auth.LoginAsync(Login, Password);
        }
        catch (Exception ex) when (NetworkErrors.IsTransient(ex))
        {
            if (!_auth.LoginOffline(Login, Password))
            {
                throw new ConvexApiException(
                    "Sem internet. Para entrar neste computador pela primeira vez, conecte-se.", 0);
            }
        }
    }

    // ---- Operador e PIN ----

    private void LoadOperators()
    {
        Operators = _auth.PinOperators.Select(o => new OperatorCard(o)).ToList();
        foreach (var card in Operators) _ = card.RefreshPhotoAsync();
        OnPropertyChanged(nameof(HasOperators));
        OnPropertyChanged(nameof(CanPickOperator));
    }

    private void OfferPin()
    {
        if (GrillAccess.NeedsPasswordChange(_auth.Session) || _auth.CurrentUserHasPin) return;
        var name = GrillAccess.FormatDisplayName(
            _auth.Session.Context?.User?.Username ?? _auth.Session.User?.Email, _auth.Session.User?.Email);
        if (_dialogs.CreatePin(name) is { } newPin) _auth.SetPin(newPin);
    }

    [RelayCommand]
    private void SelectOperator(OperatorCard? op)
    {
        if (op == null) return;
        SelectedOperator = op;
        Pin = "";
        ErrorMessage = null;
        InfoMessage = null;
        Mode = LoginMode.Pin;
        FocusRequested?.Invoke();
    }

    [RelayCommand]
    private void TypePin(string digit)
    {
        if (!IsBusy && Pin.Length < 6) Pin += digit;
    }

    [RelayCommand]
    private void ErasePin()
    {
        if (!IsBusy && Pin.Length > 0) Pin = Pin[..^1];
    }

    [RelayCommand]
    private void ShowOperators()
    {
        LoadOperators();
        Pin = "";
        ErrorMessage = null;
        InfoMessage = null;
        Mode = HasOperators ? LoginMode.Operators : LoginMode.SignIn;
        FocusRequested?.Invoke();
    }

    [RelayCommand]
    private void UsePassword()
    {
        ErrorMessage = null;
        InfoMessage = null;
        Login = "";
        Password = "";
        Mode = LoginMode.SignIn;
        FocusRequested?.Invoke();
    }

    [RelayCommand]
    private async Task SubmitPinAsync()
    {
        if (SelectedOperator is not { } op || IsBusy) return;
        if (!OfflineCredentialStore.IsValidPin(Pin))
        {
            ErrorMessage = "O PIN tem de 4 a 6 números.";
            return;
        }

        var needsPassword = false;
        await RunBusyAsync(async () =>
        {
            try
            {
                needsPassword = !_auth.LoginWithPin(op.Login, Pin);
            }
            catch (ConvexApiException ex) when (ex.StatusCode == 403)
            {
                needsPassword = true;
                throw;
            }
            if (needsPassword)
                throw new ConvexApiException("Entre com a senha para liberar o PIN deste operador.", 0);

            // Valida no servidor sem prender a entrada: sem rede, segue com o que está no computador.
            var validation = _auth.TryRestoreAsync();
            await Task.WhenAny(validation, Task.Delay(TimeSpan.FromSeconds(3)));
            if (!_auth.Session.IsAuthenticated)
            {
                needsPassword = true;
                throw new ConvexApiException("Sua sessão expirou. Entre com a senha.", 0);
            }

            await Task.WhenAny(_orgSettings.RefreshAsync(), Task.Delay(TimeSpan.FromSeconds(3)));
            _nav.Navigate(GrillAccess.RouteAfterAuth(_auth.Session));
            _ = LeaveIfRejectedAsync(validation);
        });

        Pin = "";
        if (!needsPassword) return;
        LoadOperators();
        Login = op.Login;
        Password = "";
        Mode = LoginMode.SignIn;
        FocusRequested?.Invoke();
    }

    /// <summary>A validação demorada pode terminar sem sessão depois de a tela já ter aberto.</summary>
    private async Task LeaveIfRejectedAsync(Task validation)
    {
        await validation;
        if (!_auth.Session.IsAuthenticated && _nav.CurrentKey != "Login")
            _nav.Navigate("Login");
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

    public bool HasSupport => SupportNumber().Length > 0;

    /// <summary>O número fica sempre escrito na tela, para valer também sem internet.</summary>
    public string SupportLabel => HasSupport
        ? $"Suporte: {FormatPhone(SupportNumber())}  ·  "
        : "Precisa de ajuda? ";

    public string SupportAction => HasSupport ? "Falar no WhatsApp" : "Falar com o suporte";

    private string SupportNumber()
    {
        var raw = string.IsNullOrWhiteSpace(_branding.SupportWhatsapp)
            ? _config["Support:Whatsapp"]
            : _branding.SupportWhatsapp;
        return new string((raw ?? "").Where(char.IsDigit).ToArray());
    }

    private static string FormatPhone(string digits)
    {
        if (digits.Length is not (12 or 13) || !digits.StartsWith("55")) return "+" + digits;
        var local = digits[4..];
        return $"({digits[2..4]}) {local[..^4]}-{local[^4..]}";
    }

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

        if (!NetworkInterface.GetIsNetworkAvailable())
        {
            _dialogs.Info(
                $"Este computador está sem internet.\nChame o suporte pelo celular: {FormatPhone(number)}",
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
            _dialogs.Info($"Não foi possível abrir o WhatsApp. Chame o suporte: {FormatPhone(number)}", "Suporte");
        }
    }

    private static bool IsValidEmail(string email) =>
        email.Length >= 5 && email.Contains('@') && email.IndexOf('@') > 0 &&
        email.LastIndexOf('.') > email.IndexOf('@') + 1 && email.LastIndexOf('.') < email.Length - 1 &&
        !email.Contains(' ');
}
