using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Cadastro de áreas de entrega (bairro/região com taxa, pedido mínimo e tempo).</summary>
public sealed partial class AreasEntregaViewModel : ViewModelBase
{
    private static readonly CultureInfo PtBr = new("pt-BR");

    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;

    public AreasEntregaViewModel(GrillApiService api, IDialogService dialogs)
    {
        _api = api;
        _dialogs = dialogs;
    }

    public ObservableCollection<DeliveryArea> Areas { get; } = new();

    /// <summary>Área em edição; null = cadastrando uma nova.</summary>
    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsEditing), nameof(FormTitle), nameof(SaveLabel))]
    private DeliveryArea? editing;

    public bool IsEditing => Editing != null;
    public string FormTitle => IsEditing ? $"Editando: {Editing!.Name}" : "Nova área de entrega";
    public string SaveLabel => IsEditing ? "Salvar alterações" : "Adicionar área";

    [ObservableProperty]
    private string nameText = "";

    [ObservableProperty]
    private string feeText = "";

    [ObservableProperty]
    private string minOrderText = "";

    [ObservableProperty]
    private string etaText = "";

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    private async Task ReloadAsync()
    {
        var list = await _api.GetDeliveryAreasAsync();
        Areas.Clear();
        foreach (var a in list.Where(a => a.Active)) Areas.Add(a);
    }

    private void ResetForm()
    {
        Editing = null;
        NameText = FeeText = MinOrderText = EtaText = "";
    }

    [RelayCommand]
    private void Edit(DeliveryArea? area)
    {
        if (area is null) return;
        ErrorMessage = null;
        Editing = area;
        NameText = area.Name;
        FeeText = area.Fee.ToString("0.00", PtBr);
        MinOrderText = area.MinOrder > 0 ? area.MinOrder.ToString("0.00", PtBr) : "";
        EtaText = area.EtaMinutes is > 0 ? ((int)area.EtaMinutes).ToString(PtBr) : "";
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
        if (name.Length == 0) { ErrorMessage = "Informe o nome da área (bairro ou região)."; return; }

        decimal fee = 0m, minOrder = 0m;
        if (!string.IsNullOrWhiteSpace(FeeText) && (!PriceAdjustment.TryParseAmount(FeeText, out fee) || fee < 0))
        { ErrorMessage = "Taxa de entrega inválida."; return; }
        if (!string.IsNullOrWhiteSpace(MinOrderText) && (!PriceAdjustment.TryParseAmount(MinOrderText, out minOrder) || minOrder < 0))
        { ErrorMessage = "Pedido mínimo inválido."; return; }

        int? eta = null;
        if (!string.IsNullOrWhiteSpace(EtaText))
        {
            if (!int.TryParse(EtaText.Trim(), NumberStyles.None, PtBr, out var minutes) || minutes > 600)
            { ErrorMessage = "Tempo estimado inválido (minutos)."; return; }
            eta = minutes == 0 ? null : minutes;
        }

        var editingId = Editing?.Id;
        await RunBusyAsync(async () =>
        {
            if (editingId is null)
                await _api.CreateDeliveryAreaAsync(name, fee, minOrder, eta);
            else
                await _api.UpdateDeliveryAreaAsync(editingId, name, fee, minOrder, eta);
            await ReloadAsync();
        });
        if (ErrorMessage is null) ResetForm();
    }

    [RelayCommand]
    private async Task RemoveAsync(DeliveryArea? area)
    {
        if (area is null) return;
        if (!_dialogs.Confirm($"Remover a área \"{area.Name}\"? Pedidos antigos mantêm a taxa cobrada.", "Remover área")) return;
        await RunBusyAsync(async () =>
        {
            await _api.RemoveDeliveryAreaAsync(area.Id);
            await ReloadAsync();
        });
        if (Editing?.Id == area.Id) ResetForm();
    }
}
