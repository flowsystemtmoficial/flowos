using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Motivos oferecidos ao cancelar uma venda.</summary>
public sealed partial class MotivosCancelamentoViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public MotivosCancelamentoViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<CancelReason> Items { get; } = new();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetCancelReasonsAsync();
        Items.Clear();
        foreach (var r in list) Items.Add(r);
    }

    [RelayCommand]
    private async Task AddAsync()
    {
        var name = _dialogs.Prompt("Motivo de cancelamento:", "Novo motivo");
        if (string.IsNullOrWhiteSpace(name)) return;
        await RunBusyAsync(async () =>
        {
            await _api.CreateCancelReasonAsync(name);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task RenameAsync(CancelReason? reason)
    {
        if (reason is null || string.IsNullOrWhiteSpace(reason.Id)) return;
        if (reason.IsDefault)
        {
            ErrorMessage = "Motivos padrão do sistema não podem ser renomeados.";
            return;
        }
        var name = _dialogs.Prompt("Novo texto do motivo:", "Renomear motivo", reason.Name);
        if (string.IsNullOrWhiteSpace(name) || name.Trim() == reason.Name) return;
        await RunBusyAsync(async () =>
        {
            await _api.UpdateCancelReasonAsync(reason.Id, name);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task RemoveAsync(CancelReason? reason)
    {
        if (reason is null || string.IsNullOrWhiteSpace(reason.Id)) return;
        if (!_dialogs.Confirm($"Remover o motivo \"{reason.Name}\"?", "Remover motivo")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveCancelReasonAsync(reason.Id);
            await ReloadAsync();
        });
    }
}
