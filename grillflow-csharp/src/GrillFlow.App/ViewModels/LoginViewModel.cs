using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Services;
using System.Windows.Media.Imaging;

namespace GrillFlow.App.ViewModels;

public sealed partial class LoginViewModel : ViewModelBase
{
    private readonly AuthService _auth;
    private readonly INavigationService _nav;
    private readonly BrandingService _branding;
    private readonly OrgSettingsService _orgSettings;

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

    public LoginViewModel(
        AuthService auth,
        INavigationService nav,
        IDialogService dialogs,
        BrandingService branding,
        OrgSettingsService orgSettings)
    {
        _auth = auth;
        _nav = nav;
        _ = dialogs;
        _branding = branding;
        _orgSettings = orgSettings;
        ApplyBranding();
        _branding.Changed += ApplyBranding;
    }

    private void ApplyBranding()
    {
        AppName = string.IsNullOrWhiteSpace(_branding.AppName) ? "GrillFlow" : _branding.AppName;
        LogoImage = _branding.LogoImage;
        VideoPath = _branding.LocalVideoPath;
        VideoPathChanged?.Invoke();
    }

    public event Action? VideoPathChanged;

    [RelayCommand]
    private async Task SubmitAsync()
    {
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
}
