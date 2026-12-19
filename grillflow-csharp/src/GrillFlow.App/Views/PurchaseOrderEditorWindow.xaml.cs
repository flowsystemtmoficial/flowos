using System.Collections.ObjectModel;
using System.Windows;
using System.Windows.Controls;
using GrillFlow.Core.Models;

namespace GrillFlow.App.Views;

public sealed record PurchaseOrderEditorResult(
    string SupplierId, string? ExpectedDateIso, string Notes, IReadOnlyList<StockEntryEditorLine> Items);

/// <summary>Modal de cadastro/edição de ordem de compra (rascunho).</summary>
public partial class PurchaseOrderEditorWindow : Window
{
    private readonly IReadOnlyList<Supplier> _suppliers;
    private readonly IReadOnlyList<Ingredient> _ingredients;
    private readonly ObservableCollection<StockEntryLineRow> _lines = new();

    public PurchaseOrderEditorResult? Result { get; private set; }

    public PurchaseOrderEditorWindow(
        IReadOnlyList<Supplier> suppliers, IReadOnlyList<Ingredient> ingredients, PurchaseOrder? order, PurchaseOrderDetail? existing)
    {
        InitializeComponent();
        _suppliers = suppliers;
        _ingredients = ingredients;
        SupplierBox.ItemsSource = suppliers.Select(s => s.Name).ToList();
        LinesList.ItemsSource = _lines;
        _lines.CollectionChanged += (_, _) => Refresh();

        if (existing is null)
        {
            _lines.Add(NewRow(null, "", ""));
        }
        else
        {
            SubtitleText.Text = $"Editando a ordem #{order?.Number ?? existing.Number}";
            SupplierBox.SelectedItem = suppliers.Select(s => s.Name)
                .FirstOrDefault(n => string.Equals(n, existing.SupplierName, StringComparison.OrdinalIgnoreCase));
            ExpectedBox.Text = DriverSettlementRules.DayToBr(existing.ExpectedDate);
            NotesBox.Text = existing.Notes ?? "";
            foreach (var it in existing.Items)
            {
                var ing = ingredients.FirstOrDefault(i => i.Id == it.IngredientId);
                if (ing != null) _lines.Add(NewRow(ing, IngredientRules.Qty(it.Quantity), IngredientRules.Qty(it.UnitCost)));
            }
        }
        Refresh();
    }

    private StockEntryLineRow NewRow(Ingredient? ing, string qty, string cost)
    {
        var row = new StockEntryLineRow(_ingredients, ing, qty, cost, "");
        row.PropertyChanged += (_, _) => Refresh();
        return row;
    }

    private void Refresh()
    {
        TotalText.Text = DriverSettlementRules.Money(_lines.Sum(l => (l.Quantity ?? 0) * l.UnitCost));
        EmptyText.Visibility = _lines.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
    }

    private void AddLine_Click(object sender, RoutedEventArgs e) => _lines.Add(NewRow(null, "", ""));

    private void RemoveLine_Click(object sender, RoutedEventArgs e)
    {
        if (sender is Button { Tag: StockEntryLineRow row }) _lines.Remove(row);
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        if (SupplierBox.SelectedItem is not string name || _suppliers.FirstOrDefault(s => s.Name == name) is not { } supplier)
        { ErrorText.Text = "Escolha o fornecedor."; return; }
        string? expected = null;
        if (!string.IsNullOrWhiteSpace(ExpectedBox.Text))
        {
            if (!DriverSettlementRules.TryBrToIso(ExpectedBox.Text, out var iso)) { ErrorText.Text = "Previsão de entrega inválida (use dd/mm/aaaa)."; return; }
            expected = iso;
        }
        if (_lines.Count == 0) { ErrorText.Text = "Inclua ao menos um item na ordem."; return; }

        var items = new List<StockEntryEditorLine>();
        foreach (var l in _lines)
        {
            if (l.Ingredient is null) { ErrorText.Text = "Escolha o ingrediente de todos os itens."; return; }
            if (l.Quantity is not > 0) { ErrorText.Text = $"Informe a quantidade de {l.Ingredient.Name}."; return; }
            items.Add(new StockEntryEditorLine(l.Ingredient.Id, l.Quantity.Value, l.UnitCost));
        }
        if (items.GroupBy(i => i.IngredientId).Any(g => g.Count() > 1)) { ErrorText.Text = "Há ingredientes repetidos na ordem."; return; }

        Result = new PurchaseOrderEditorResult(supplier.Id, expected, NotesBox.Text.Trim(), items);
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
