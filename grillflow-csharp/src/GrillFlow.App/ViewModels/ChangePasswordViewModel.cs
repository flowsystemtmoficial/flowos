using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class ChangePasswordViewModel : ViewModelBase
{
    private readonly AuthService _auth;
    private readonly INavigationService _nav;

    [ObservableProperty]
    private string currentPassword = "";

    [ObservableProperty]
    private string newPassword = "";

    [ObservableProperty]
    private string confirmPassword = "";

    public ChangePasswordViewModel(AuthService auth, INavigationService nav)
    {
        _auth = auth;
        _nav = nav;
    }

    [RelayCommand]
    private async Task SubmitAsync()
    {
        if (string.IsNullOrWhiteSpace(CurrentPassword) || string.IsNullOrWhiteSpace(NewPassword))
        {
            ErrorMessage = "Preencha a senha atual e a nova senha.";
            return;
        }

        if (NewPassword.Length < 6)
        {
            ErrorMessage = "A nova senha deve ter no mínimo 6 caracteres.";
            return;
        }

        if (!string.Equals(NewPassword, ConfirmPassword, StringComparison.Ordinal))
        {
            ErrorMessage = "A confirmação não confere com a nova senha.";
            return;
        }

        await RunBusyAsync(async () =>
        {
            await _auth.ChangePasswordAsync(CurrentPassword, NewPassword);
            _nav.Navigate(GrillAccess.RouteAfterAuth(_auth.Session));
        });
    }
}
