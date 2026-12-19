using System.Collections.ObjectModel;
using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Histórico de entradas, saídas e ajustes de estoque (ingredientes e produtos).</summary>
public sealed partial class MovimentacoesEstoqueViewModel : ViewModelBase
{
    private readonly GrillApiService _api;

    public MovimentacoesEstoqueViewModel(GrillApiService api)
    {
        _api = api;
        var pt = new CultureInfo("pt-BR");
        var today = DateTime.Today;
        fromText = today.AddDays(-6).ToString("dd/MM/yyyy", pt);
        toText = today.ToString("dd/MM/yyyy", pt);
    }

    public ObservableCollection<StockMovement> Items { get; } = new();
    public IReadOnlyList<string> KindOptions { get; } = ["Todos", "Ingredientes", "Produtos"];
    public IReadOnlyList<string> TypeOptions { get; } = ["Todas", "Entrada", "Saída", "Ajuste"];

    [ObservableProperty] private string fromText;
    [ObservableProperty] private string toText;
    [ObservableProperty] private string selectedKind = "Todos";
    [ObservableProperty] private string selectedType = "Todas";
    [ObservableProperty] private string searchText = "";
    [ObservableProperty] private string summaryText = "";

    public bool IsEmpty => Items.Count == 0;

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(SearchCoreAsync);

    [RelayCommand]
    private async Task SearchAsync() => await RunBusyAsync(SearchCoreAsync);

    private async Task SearchCoreAsync()
    {
        if (DriverSettlementRules.ValidateRange(FromText, ToText, out var from, out var to) is { } error)
        {
            ErrorMessage = error;
            return;
        }
        var kind = SelectedKind switch { "Ingredientes" => "ingrediente", "Produtos" => "produto", _ => "todos" };
        var type = SelectedType switch { "Entrada" => "entrada", "Saída" => "saida", "Ajuste" => "ajuste", _ => null };
        var search = string.IsNullOrWhiteSpace(SearchText) ? null : SearchText.Trim();

        var result = await _api.GetStockMovementsAsync(from, to, kind, type, search);
        Items.Clear();
        foreach (var m in result.Items) Items.Add(m);
        SummaryText = $"{result.Items.Count} movimentação(ões) · {result.Entries} entrada(s) · {result.Exits} saída(s)";
        OnPropertyChanged(nameof(IsEmpty));
    }
}
