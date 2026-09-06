using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class EquipeViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public ObservableCollection<Employee> Employees { get; } = new();

    public EquipeViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(async () =>
    {
        Employees.Clear();
        foreach (var e in await _api.GetEmployeesAsync()) Employees.Add(e);
    });

    [RelayCommand]
    private async Task NewAsync() => await OpenEditorAsync(null);

    [RelayCommand]
    private async Task OpenAsync(Employee? employee)
    {
        if (employee == null) return;
        await OpenEditorAsync(employee);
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
                await _api.CreateEmployeeAccountAsync(new
                {
                    name = result.Name,
                    username = result.Username,
                    password = result.Password,
                    cargo = result.Role,
                    avatarUrl = result.AvatarUrl ?? employee?.AvatarUrl,
                    corCargo = result.CorCargo ?? employee?.CorCargo,
                });
                _dialogs.Info("Conta criada.");
            }
            else if (result.Saved)
            {
                if (employee == null)
                {
                    await _api.CreateEmployeeAsync(new
                    {
                        nome = result.Name,
                        cargo = result.Role,
                    });
                }
                else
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
            }

            await LoadAsync();
        });
    }
}
