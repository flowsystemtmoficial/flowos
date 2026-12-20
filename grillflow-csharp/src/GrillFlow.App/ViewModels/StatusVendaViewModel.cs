using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Status da venda (nome + cor). Os padrões só aceitam troca de cor.</summary>
public sealed partial class StatusVendaViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public StatusVendaViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<SaleStatus> Items { get; } = new();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetSaleStatusesAsync();
        Items.Clear();
        foreach (var s in list) Items.Add(s);
    }

    private string? AskColor(string current)
    {
        var text = _dialogs.Prompt("Cor do status em hexadecimal (ex.: #22C55E):", "Cor do status", current);
        if (string.IsNullOrWhiteSpace(text)) return null;
        var color = text.Trim();
        if (!System.Text.RegularExpressions.Regex.IsMatch(color, "^#[0-9a-fA-F]{6}$"))
        {
            ErrorMessage = "Cor inválida. Use o formato #RRGGBB.";
            return null;
        }
        return color.ToUpperInvariant();
    }

    [RelayCommand]
    private async Task AddAsync()
    {
        var name = _dialogs.Prompt("Nome do status:", "Novo status");
        if (string.IsNullOrWhiteSpace(name)) return;
        var color = AskColor("#6B7280");
        if (color is null) return;
        await RunBusyAsync(async () =>
        {
            await _api.CreateSaleStatusAsync(name, color);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task EditAsync(SaleStatus? status)
    {
        if (status is null || string.IsNullOrWhiteSpace(status.Id)) return;
        var name = status.Name;
        if (!status.IsDefault)
        {
            var typed = _dialogs.Prompt("Nome do status:", "Editar status", status.Name);
            if (string.IsNullOrWhiteSpace(typed)) return;
            name = typed.Trim();
        }
        var color = AskColor(status.Color);
        if (color is null) return;
        await RunBusyAsync(async () =>
        {
            await _api.UpdateSaleStatusAsync(status.Id, name, color);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task RemoveAsync(SaleStatus? status)
    {
        if (status is null || string.IsNullOrWhiteSpace(status.Id)) return;
        if (status.IsDefault)
        {
            ErrorMessage = "Status padrão do sistema não pode ser removido.";
            return;
        }
        if (!_dialogs.Confirm($"Remover o status \"{status.Name}\"?", "Remover status")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveSaleStatusAsync(status.Id);
            await ReloadAsync();
        });
    }
}
