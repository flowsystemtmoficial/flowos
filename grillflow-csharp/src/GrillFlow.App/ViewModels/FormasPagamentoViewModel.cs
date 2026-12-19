using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro das formas de pagamento: criar, editar, ativar/desativar e ordenar.</summary>
public sealed partial class FormasPagamentoViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public FormasPagamentoViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
        selectedType = PaymentTypes.Label("other");
    }

    public ObservableCollection<PaymentMethod> Methods { get; } = new();
    public IReadOnlyList<string> TypeOptions { get; } = PaymentTypes.All.Select(t => t.Label).ToList();

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private PaymentMethod? editing;

    [ObservableProperty] private string nameText = "";
    [ObservableProperty] private string selectedType;

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Name}" : "Nova forma de pagamento";
    public string SaveLabel => IsEditing ? "Salvar alterações" : "Adicionar";

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetAllPaymentMethodsAsync();
        Methods.Clear();
        foreach (var m in list) Methods.Add(m);
    }

    private void ResetForm()
    {
        Editing = null;
        NameText = "";
        SelectedType = PaymentTypes.Label("other");
    }

    [RelayCommand]
    private void Edit(PaymentMethod? method)
    {
        if (method is null) return;
        ErrorMessage = null;
        Editing = method;
        NameText = method.Name;
        SelectedType = PaymentTypes.Label(method.Type);
    }

    [RelayCommand]
    private void CancelEdit()
    {
        ErrorMessage = null;
        ResetForm();
    }

    [RelayCommand]
    private async Task SaveAsync()
    {
        var name = NameText.Trim();
        if (name.Length == 0) { ErrorMessage = "Informe o nome da forma de pagamento."; return; }
        var type = PaymentTypes.CodeOf(SelectedType);
        var current = Editing;

        await RunBusyAsync(async () =>
        {
            if (current is null) await _api.CreatePaymentMethodAsync(name, type);
            else await _api.UpdatePaymentMethodAsync(current.Id, name, type, current.Active);
            await ReloadAsync();
        });
        if (ErrorMessage is null) ResetForm();
    }

    [RelayCommand]
    private async Task ToggleActiveAsync(PaymentMethod? method)
    {
        if (method is null) return;
        if (method.Active && !_dialogs.Confirm(
                $"Desativar \"{method.Name}\"? Ela deixa de aparecer no PDV; as vendas antigas continuam como estão.",
                "Desativar forma de pagamento")) return;
        await RunBusyAsync(async () =>
        {
            await _api.UpdatePaymentMethodAsync(method.Id, method.Name, method.Type, !method.Active);
            await ReloadAsync();
        });
    }

    [RelayCommand] private Task MoveUpAsync(PaymentMethod? method) => MoveAsync(method, -1);
    [RelayCommand] private Task MoveDownAsync(PaymentMethod? method) => MoveAsync(method, 1);

    private async Task MoveAsync(PaymentMethod? method, int delta)
    {
        if (method is null) return;
        var index = Methods.IndexOf(method);
        var target = index + delta;
        if (index < 0 || target < 0 || target >= Methods.Count) return;
        var ids = Methods.Select(m => m.Id).ToList();
        (ids[index], ids[target]) = (ids[target], ids[index]);
        await RunBusyAsync(async () =>
        {
            await _api.ReorderPaymentMethodsAsync(ids);
            await ReloadAsync();
        });
    }
}
