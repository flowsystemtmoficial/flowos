using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class PermissionItemVm : ObservableObject
{
    public PermissionItemVm(string key, string label, bool isChecked)
    {
        Key = key;
        Label = label;
        this.isChecked = isChecked;
    }

    public string Key { get; }
    public string Label { get; }

    [ObservableProperty]
    private bool isChecked;
}

public sealed partial class PermissionGroupVm : ObservableObject
{
    public PermissionGroupVm(string title, IEnumerable<PermissionItemVm> items)
    {
        Title = title;
        Items = new ObservableCollection<PermissionItemVm>(items);
        foreach (var item in Items) item.PropertyChanged += (_, _) => OnPropertyChanged(nameof(AllChecked));
    }

    public string Title { get; }
    public ObservableCollection<PermissionItemVm> Items { get; }

    /// <summary>Checkbox do cabeçalho: marca/desmarca o grupo todo.</summary>
    public bool AllChecked
    {
        get => Items.Count > 0 && Items.All(i => i.IsChecked);
        set
        {
            foreach (var item in Items) item.IsChecked = value;
            OnPropertyChanged();
        }
    }
}

/// <summary>Tela de permissões de um usuário (módulos liberados por grupo).</summary>
public sealed partial class UsuarioPermissoesViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly INavigationService _nav;
    private readonly IDialogService _dialogs;
    private Employee? _employee;

    public UsuarioPermissoesViewModel(GrillApiService api, INavigationService nav, IDialogService dialogs)
    {
        _api = api;
        _nav = nav;
        _dialogs = dialogs;
    }

    public ObservableCollection<PermissionGroupVm> Groups { get; } = new();

    [ObservableProperty]
    private string title = "Permissões";

    [ObservableProperty]
    private string notice = "";

    /// <summary>Gerente é administrador: o acesso total não é restringido por esta lista.</summary>
    [ObservableProperty]
    private bool isEditable = true;

    [RelayCommand]
    private void Load()
    {
        Groups.Clear();
        _employee = _nav.Parameter as Employee;
        if (_employee == null)
        {
            _nav.Navigate("Usuarios");
            return;
        }

        Title = $"Permissões - {_employee.Name}";
        var role = RoleForCargo(_employee.Role);
        IsEditable = !GrillAccess.IsAdmin(role);
        Notice = IsEditable
            ? (_employee.Permissions == null
                ? "Usando o padrão do cargo. Ao salvar, esta lista passa a valer só para este usuário."
                : "Permissões personalizadas para este usuário.")
            : "Gerente tem acesso total. As permissões abaixo não se aplicam.";

        foreach (var group in GrillAccess.PermissionGroups)
        {
            var items = group.Items.Where(i => !IsNotGrantable(i.Key)).ToList();
            if (items.Count == 0) continue;
            Groups.Add(new PermissionGroupVm(group.Title, items.Select(i =>
                new PermissionItemVm(i.Key, i.Label, IsGranted(role, i.Key)))));
        }
    }

    /// <summary>Escondidas ou só do administrador da plataforma: não dá para liberar a um usuário da loja.</summary>
    private static bool IsNotGrantable(string key) => GrillAccess.IsHidden(key) || GrillAccess.IsPlatformOnly(key);

    private bool IsGranted(string role, string key) =>
        key == GrillAccess.GiveDiscountKey
            ? GrillAccess.CanGiveDiscount(role, _employee?.Permissions)
            : _employee?.Permissions != null
            ? _employee.Permissions.Contains(key, StringComparer.OrdinalIgnoreCase)
            : GrillAccess.CanAccessModule(role, key);

    /// <summary>Cargo do colaborador → papel de login (mesma regra do servidor: mapCargoToAuthRole).</summary>
    internal static string RoleForCargo(string? cargo)
    {
        var c = (cargo ?? "").ToLowerInvariant();
        if (c.Contains("gerente")) return GrillAccess.RoleAdmin;
        if (c.Contains("caixa")) return GrillAccess.RoleCaixa;
        if (c.Contains("churrasqueiro") || c.Contains("cozinha")) return GrillAccess.RoleCozinheiro;
        return GrillAccess.RoleGarcom;
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        if (_employee == null || !IsEditable) return;
        var keys = Groups.SelectMany(g => g.Items).Where(i => i.IsChecked).Select(i => i.Key).ToList();
        // Telas fora da lista: mantém o que o usuário já tinha, para quando voltarem.
        keys.AddRange((_employee.Permissions ?? []).Where(IsNotGrantable));
        await RunBusyAsync(async () =>
        {
            await _api.SetEmployeePermissionsAsync(_employee.Id, keys);
            _dialogs.Info("Permissões salvas. Valem no próximo login do usuário.", "Permissões");
            _nav.Navigate("Usuarios");
        });
    }

    [RelayCommand]
    private async Task RestoreDefaultAsync()
    {
        if (_employee == null || !IsEditable) return;
        if (!_dialogs.Confirm("Voltar ao padrão do cargo? As permissões personalizadas deste usuário serão removidas."))
            return;
        await RunBusyAsync(async () =>
        {
            await _api.SetEmployeePermissionsAsync(_employee.Id, null);
            _nav.Navigate("Usuarios");
        });
    }

    [RelayCommand]
    private void Back() => _nav.Navigate("Usuarios");
}
