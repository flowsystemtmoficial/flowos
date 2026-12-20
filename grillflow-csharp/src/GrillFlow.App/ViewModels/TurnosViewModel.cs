using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Turnos de trabalho da loja (nome + horário inicial e final).</summary>
public sealed partial class TurnosViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public TurnosViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<Shift> Items { get; } = new();

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetShiftsAsync();
        Items.Clear();
        foreach (var s in list) Items.Add(s);
    }

    private string? AskTime(string label, string current)
    {
        var text = _dialogs.Prompt($"{label} (HH:MM):", "Horário do turno", current);
        if (string.IsNullOrWhiteSpace(text)) return null;
        var time = Shift.NormalizeTime(text);
        if (time is null) ErrorMessage = "Horário inválido. Use HH:MM, por exemplo 18:30.";
        return time;
    }

    private (string Name, string Start, string End)? Ask(Shift? existing)
    {
        var name = _dialogs.Prompt("Nome do turno:", existing is null ? "Novo turno" : "Editar turno", existing?.Name ?? "");
        if (string.IsNullOrWhiteSpace(name)) return null;
        var start = AskTime("Horário inicial", existing?.StartTime ?? "");
        if (start is null) return null;
        var end = AskTime("Horário final", existing?.EndTime ?? "");
        if (end is null) return null;
        return (name.Trim(), start, end);
    }

    [RelayCommand]
    private async Task AddAsync()
    {
        if (Ask(null) is not { } s) return;
        await RunBusyAsync(async () =>
        {
            await _api.CreateShiftAsync(s.Name, s.Start, s.End);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task EditAsync(Shift? shift)
    {
        if (shift is null || string.IsNullOrWhiteSpace(shift.Id)) return;
        if (Ask(shift) is not { } s) return;
        await RunBusyAsync(async () =>
        {
            await _api.UpdateShiftAsync(shift.Id, s.Name, s.Start, s.End);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task RemoveAsync(Shift? shift)
    {
        if (shift is null || string.IsNullOrWhiteSpace(shift.Id)) return;
        if (!_dialogs.Confirm($"Remover o turno \"{shift.Name}\"?", "Remover turno")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveShiftAsync(shift.Id);
            await ReloadAsync();
        });
    }
}
