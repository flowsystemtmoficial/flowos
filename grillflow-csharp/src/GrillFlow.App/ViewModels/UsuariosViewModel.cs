using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>
/// Usuários e permissões: tabela Nome / E-mail / Ações (editar, permissões, redefinir senha).
/// Reaproveita a carga e o editor de colaborador da <see cref="EquipeViewModel"/>.
/// </summary>
public sealed partial class UsuariosViewModel : EquipeViewModel
{
    private readonly INavigationService _nav;

    public UsuariosViewModel(GrillApiService api, IDialogService dialogs, INavigationService nav) : base(api, dialogs) =>
        _nav = nav;

    public override string Title => "Usuários";

    [RelayCommand]
    private void Permissions(Employee? employee)
    {
        if (employee == null) return;
        if (!employee.HasAccount)
        {
            _dialogs.Info("Este colaborador ainda não tem login. Clique no lápis e use \"Criar conta\" primeiro.");
            return;
        }
        _nav.Navigate("UsuarioPermissoes", employee);
    }

    [RelayCommand]
    private async Task ResetPasswordAsync(Employee? employee)
    {
        if (employee == null) return;
        if (!employee.HasAccount)
        {
            // Sem login ainda: cai no editor, que cria a conta com a senha inicial.
            await OpenCommand.ExecuteAsync(employee);
            return;
        }

        var password = _dialogs.Prompt(
            $"Nova senha para {employee.Name} ({employee.EmailText}). Ele(a) terá de trocá-la no próximo acesso.",
            "Redefinir senha",
            GrillUsernames.SuggestPassword(employee.Role))?.Trim();
        if (string.IsNullOrEmpty(password)) return;

        await RunBusyAsync(async () =>
        {
            await _api.ResetEmployeePasswordAsync(employee.Id, password);
            _dialogs.Info(GrillUsernames.FormatCredentials(employee.Username ?? employee.EmailText, password), "Senha redefinida");
        });
    }
}
