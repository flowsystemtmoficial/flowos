using System.Collections.ObjectModel;
using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using CommunityToolkit.Mvvm.ComponentModel;
using GrillFlow.Core.Models;

namespace GrillFlow.App.Views;

public sealed record StockEntryEditorLine(string IngredientId, decimal Quantity, decimal UnitCost);

public sealed record StockEntryEditorResult(
    string Number, string? SupplierId, string IssueDate, string Notes, IReadOnlyList<StockEntryEditorLine> Items);

/// <summary>Linha editável da nota (ingrediente, quantidade e custo unitário).</summary>
public sealed partial class StockEntryLineRow : ObservableObject
{
    public StockEntryLineRow(IReadOnlyList<Ingredient> options, Ingredient? ingredient, string quantity, string cost, string hint)
    {
        IngredientOptions = options;
        this.ingredient = ingredient;
        quantityText = quantity;
        costText = cost;
        Hint = hint;
    }

    public IReadOnlyList<Ingredient> IngredientOptions { get; }
    public string Hint { get; }
    [ObservableProperty, NotifyPropertyChangedFor(nameof(TotalText))] private Ingredient? ingredient;
    [ObservableProperty, NotifyPropertyChangedFor(nameof(TotalText))] private string quantityText;
    [ObservableProperty, NotifyPropertyChangedFor(nameof(TotalText))] private string costText;

    public decimal? Quantity => IngredientRules.TryParseQty(QuantityText, out var q) ? q : null;
    public decimal UnitCost => IngredientRules.TryParseQty(CostText, out var c) ? c : 0m;
    public string TotalText => DriverSettlementRules.Money((Quantity ?? 0) * UnitCost);
}

/// <summary>Cadastro manual de nota de entrada; também recebe os dados de uma NF-e importada.</summary>
public partial class StockEntryEditorWindow : Window
{
    private const string NoSupplier = "(sem fornecedor)";
    private static readonly CultureInfo PtBr = new("pt-BR");

    private readonly IReadOnlyList<Supplier> _suppliers;
    private readonly IReadOnlyList<Ingredient> _ingredients;
    private readonly ObservableCollection<StockEntryLineRow> _lines = new();

    public StockEntryEditorResult? Result { get; private set; }

    public StockEntryEditorWindow(IReadOnlyList<Supplier> suppliers, IReadOnlyList<Ingredient> ingredients, NfeData? import)
    {
        InitializeComponent();
        _suppliers = suppliers;
        _ingredients = ingredients;

        var names = new List<string> { NoSupplier };
        names.AddRange(suppliers.Select(s => s.Name));
        SupplierBox.ItemsSource = names;
        SupplierBox.SelectedIndex = 0;
        IssueBox.Text = DateTime.Today.ToString("dd/MM/yyyy", PtBr);
        LinesList.ItemsSource = _lines;
        _lines.CollectionChanged += (_, _) => RefreshTotal();

        if (import is null)
        {
            _lines.Add(NewRow());
        }
        else
        {
            TitleText.Text = "Importação de NF-e";
            NumberBox.Text = import.Number;
            if (DriverSettlementRules.DayToBr(import.IssueDateIso) is { Length: > 0 } br) IssueBox.Text = br;
            var supplier = MatchSupplier(import);
            if (supplier is not null) SupplierBox.SelectedItem = supplier.Name;
            SubtitleText.Text = supplier is null
                ? $"Fornecedor da NF-e: {import.SupplierName} (não cadastrado). Escolha um fornecedor ou deixe sem fornecedor."
                : $"Fornecedor da NF-e: {import.SupplierName}.";
            foreach (var item in import.Items)
            {
                var match = _ingredients.FirstOrDefault(i => string.Equals(i.Name.Trim(), item.Name.Trim(), StringComparison.CurrentCultureIgnoreCase));
                var hint = match is null ? $"NF-e: {item.Name} ({item.Unit}) — escolha o ingrediente correspondente" : "";
                var row = new StockEntryLineRow(_ingredients, match, IngredientRules.Qty(item.Quantity), IngredientRules.Qty(item.UnitCost), hint);
                row.PropertyChanged += (_, _) => RefreshTotal();
                _lines.Add(row);
            }
        }
        Loaded += (_, _) => NumberBox.Focus();
    }

    private Supplier? MatchSupplier(NfeData nfe)
    {
        var doc = StoreProfileRules.Digits(nfe.SupplierDocument);
        return _suppliers.FirstOrDefault(s => doc.Length > 0 && StoreProfileRules.Digits(s.Document) == doc)
               ?? _suppliers.FirstOrDefault(s => string.Equals(s.Name.Trim(), nfe.SupplierName.Trim(), StringComparison.CurrentCultureIgnoreCase));
    }

    private StockEntryLineRow NewRow()
    {
        var row = new StockEntryLineRow(_ingredients, null, "", "", "");
        row.PropertyChanged += (_, _) => RefreshTotal();
        return row;
    }

    private void RefreshTotal() =>
        TotalText.Text = DriverSettlementRules.Money(_lines.Sum(l => (l.Quantity ?? 0) * l.UnitCost));

    private void AddLine_Click(object sender, RoutedEventArgs e) => _lines.Add(NewRow());

    private void RemoveLine_Click(object sender, RoutedEventArgs e)
    {
        if (sender is Button { Tag: StockEntryLineRow row }) _lines.Remove(row);
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        if (!DriverSettlementRules.TryBrToIso(IssueBox.Text, out var issue)) { ErrorText.Text = "Data de emissão inválida (use dd/mm/aaaa)."; return; }
        if (_lines.Count == 0) { ErrorText.Text = "Inclua ao menos um item na nota."; return; }

        var items = new List<StockEntryEditorLine>();
        foreach (var l in _lines)
        {
            if (l.Ingredient is null) { ErrorText.Text = "Escolha o ingrediente de todos os itens."; return; }
            if (l.Quantity is not > 0) { ErrorText.Text = $"Informe a quantidade de {l.Ingredient.Name}."; return; }
            items.Add(new StockEntryEditorLine(l.Ingredient.Id, l.Quantity.Value, l.UnitCost));
        }
        if (items.GroupBy(i => i.IngredientId).Any(g => g.Count() > 1)) { ErrorText.Text = "Há ingredientes repetidos na nota."; return; }

        var supplierId = SupplierBox.SelectedItem is string n && n != NoSupplier
            ? _suppliers.FirstOrDefault(s => s.Name == n)?.Id : null;
        Result = new StockEntryEditorResult(NumberBox.Text.Trim(), supplierId, issue, NotesBox.Text.Trim(), items);
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
