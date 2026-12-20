using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public partial class EquipeViewModel : ViewModelBase
{
    protected readonly GrillApiService _api;
    protected readonly IDialogService _dialogs;

    public ObservableCollection<Employee> Employees { get; } = new();

    /// <summary>Título e texto de apoio da tela (Garçons e Usuários reaproveitam esta tela).</summary>
    public virtual string Title => "Equipe";
    public virtual string Subtitle => "";

    /// <summary>Filtro da lista; telas derivadas restringem por cargo.</summary>
    protected virtual bool Include(Employee employee) => true;

    public EquipeViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadEmployeesAsync);

    [RelayCommand]
    private async Task NewAsync() => await OpenEditorAsync(null);

    [RelayCommand]
    private async Task OpenAsync(Employee? employee)
    {
        if (employee == null) return;
        await OpenEditorAsync(employee);
    }

    private async Task ReloadEmployeesAsync()
    {
        Employees.Clear();
        foreach (var e in await _api.GetEmployeesAsync()) if (Include(e)) Employees.Add(e);
    }

    private async Task OpenEditorAsync(Employee? employee)
    {
        var result = _dialogs.EditEmployee(employee);
        if (result == null) return;

        await RunBusyAsync(async () =>
        {
            if (result.Deleted && employee != null)
            {
                await _api.RemoveEmployeeAsync(employee.Id);
            }
            else if (result.Toggled && employee != null)
            {
                await _api.ToggleEmployeeStatusAsync(employee.Id);
            }
            else if (result.CreateAccount)
            {
                var username = result.Username?.Trim().ToLowerInvariant() ?? "";
                var password = result.Password ?? "";
                var check = await _api.CheckUsernameAsync(username);
                if (check is { Available: false })
                {
                    throw new InvalidOperationException(GrillUsernames.FormatTaken(username, check));
                }

                await _api.CreateEmployeeAccountAsync(new
                {
                    name = result.Name,
                    username,
                    password,
                    cargo = result.Role,
                    avatarUrl = result.AvatarUrl ?? employee?.AvatarUrl,
                    corCargo = result.CorCargo ?? employee?.CorCargo,
                    employeeId = employee?.Id,
                });
                _dialogs.Info(GrillUsernames.FormatCredentials(username, password), "Conta criada");
            }
            else if (result.Saved && employee != null)
            {
                await _api.EditEmployeeAsync(new
                {
                    id = employee.Id,
                    nome = result.Name,
                    cargo = result.Role,
                    avatarUrl = result.AvatarUrl ?? employee.AvatarUrl,
                    corCargo = result.CorCargo ?? employee.CorCargo,
                });
            }

            await ReloadEmployeesAsync();
        });
    }
}
