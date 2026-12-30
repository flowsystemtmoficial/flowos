using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using MenuItem = GrillFlow.Core.Models.MenuItem;

namespace GrillFlow.App.Views;

/// <summary>Produto da lista de vínculos do grupo.</summary>
public sealed class ProductPick
{
    public required string Id { get; init; }
    public required string Nome { get; init; }
    public bool IsSelected { get; set; }
}

/// <summary>Editor de um grupo de opções global: descrição, tipo, limites, produtos vinculados e itens.</summary>
public partial class OptionGroupEditorWindow : Window
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    private readonly OptionGroupDef? _existing;
    private readonly ObservableCollection<ProductPick> _products = [];
    private readonly List<ItemRow> _rows = [];

    public OptionGroupDef? Result { get; private set; }

    public OptionGroupEditorWindow(OptionGroupDef? existing, string defaultTipo, IReadOnlyList<MenuItem> products)
    {
        InitializeComponent();
        _existing = existing;
        var tipo = existing?.Tipo ?? defaultTipo;
        Title = existing == null ? "Novo grupo de opções" : "Editar grupo de opções";
        TitleText.Text = Title;

        TipoBox.Items.Add("Escolha única");
        TipoBox.Items.Add("Múltipla escolha");
        TipoBox.SelectedIndex = string.Equals(tipo, OptionGroup.VariationType, StringComparison.OrdinalIgnoreCase) ? 0 : 1;

        NomeBox.Text = existing?.Nome ?? "";
        AtivoBox.IsChecked = existing?.Ativo ?? true;
        ObrigatorioBox.IsChecked = existing?.Obrigatorio ?? TipoBox.SelectedIndex == 0;
        MinBox.Text = existing is { Min: > 0 } ? existing.Min.ToString(Pt) : "";
        MaxBox.Text = existing is { IsVariation: false, Max: > 0 } ? existing.Max.ToString(Pt) : "";

        var linked = new HashSet<string>(existing?.ProdutoIds ?? [], StringComparer.OrdinalIgnoreCase);
        foreach (var p in products.OrderBy(p => p.Nome, StringComparer.CurrentCultureIgnoreCase))
            _products.Add(new ProductPick { Id = p.Id, Nome = p.Nome, IsSelected = linked.Contains(p.Id) });
        ProductsList.ItemsSource = _products;
        UpdateProductsCount();

        foreach (var o in existing?.Opcoes ?? []) AddRow(o);
        if (_rows.Count == 0) AddRow(null);

        ApplyType();
        NomeBox.Focus();
    }

    private bool IsVariation => TipoBox.SelectedIndex == 0;

    private void Tipo_Changed(object sender, SelectionChangedEventArgs e) => ApplyType();

    private void ApplyType()
    {
        if (LimitsPanel is null) return;
        LimitsPanel.Visibility = IsVariation ? Visibility.Collapsed : Visibility.Visible;
        PriceHeader.Text = IsVariation ? "PREÇO (SUBSTITUI)" : "PREÇO (SOMA)";
    }

    private void ProductSearch_Changed(object sender, TextChangedEventArgs e)
    {
        var term = ProductSearch.Text.Trim();
        var view = CollectionViewSource.GetDefaultView(_products);
        view.Filter = term.Length == 0 ? null : o => o is ProductPick p && GrillFlow.Core.TextSearch.ContainsIgnoreDiacritics(p.Nome, term);
    }

    private void Product_Toggled(object sender, RoutedEventArgs e) => UpdateProductsCount();

    private void UpdateProductsCount() => ProductsCount.Text = $"{_products.Count(p => p.IsSelected)} de {_products.Count} marcados";

    private void AddItem_Click(object sender, RoutedEventArgs e) => AddRow(null);

    private void AddRow(OptionChoice? choice)
    {
        var row = new ItemRow(choice, r =>
        {
            _rows.Remove(r);
            ItemsPanel.Children.Remove(r.Root);
        });
        _rows.Add(row);
        ItemsPanel.Children.Add(row.Root);
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        var nome = NomeBox.Text.Trim();
        if (nome.Length == 0) { ErrorText.Text = "Informe a descrição do grupo."; return; }

        var choices = new List<OptionChoice>();
        foreach (var row in _rows)
        {
            var choice = row.ToChoice(out var problem);
            if (problem != null) { ErrorText.Text = problem; return; }
            if (choice != null) choices.Add(choice);
        }

        if (choices.Count == 0) { ErrorText.Text = "Adicione pelo menos um item."; return; }

        var variation = IsVariation;
        // Na variação o preço substitui o do produto: vazio ou zerado não salva.
        if (variation && choices.FirstOrDefault(c => Math.Round(c.Preco, 2) <= 0) is { } semPreco)
        {
            ErrorText.Text = $"Informe o preço de \"{semPreco.Nome}\". O preço da variação substitui o do produto.";
            return;
        }

        int.TryParse(MinBox.Text.Trim(), out var min);
        int.TryParse(MaxBox.Text.Trim(), out var max);
        var obrigatorio = ObrigatorioBox.IsChecked == true;
        if (variation) { min = obrigatorio ? 1 : 0; max = 1; }
        else if (max <= 0 || max > choices.Count) max = choices.Count;
        if (!variation && min > max) { ErrorText.Text = "O mínimo não pode ser maior que o máximo."; return; }

        Result = new OptionGroupDef
        {
            Id = _existing?.Id ?? "",
            Nome = nome,
            Tipo = variation ? OptionGroup.VariationType : OptionGroup.AddonType,
            Obrigatorio = obrigatorio,
            Min = obrigatorio ? Math.Max(1, min) : 0,
            Max = max,
            Ativo = AtivoBox.IsChecked != false,
            Opcoes = choices,
            ProdutoIds = _products.Where(p => p.IsSelected).Select(p => p.Id).ToList(),
        };
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;

    /// <summary>Linha de um item: descrição, preço, ativo e remover.</summary>
    private sealed class ItemRow
    {
        private readonly TextBox _nome = new() { Margin = new Thickness(0, 0, 8, 0) };
        private readonly TextBox _preco = new() { Margin = new Thickness(0, 0, 8, 0) };
        private readonly CheckBox _ativo = new() { IsChecked = true, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };

        public Grid Root { get; }

        public ItemRow(OptionChoice? choice, Action<ItemRow> onRemove)
        {
            _nome.Text = choice?.Nome ?? "";
            _preco.Text = choice is { Preco: > 0 } ? choice.Preco.ToString("0.00", Pt) : "";
            _ativo.IsChecked = choice?.Ativo ?? true;

            Root = new Grid { Margin = new Thickness(0, 0, 0, 6) };
            Root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            Root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(110) });
            Root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(60) });
            Root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(40) });
            var remove = new Button
            {
                Content = "✕", Foreground = System.Windows.Media.Brushes.IndianRed, ToolTip = "Remover item",
                Style = (Style)Application.Current.FindResource("GhostButton"),
            };
            remove.Click += (_, _) => onRemove(this);
            Grid.SetColumn(_preco, 1);
            Grid.SetColumn(_ativo, 2);
            Grid.SetColumn(remove, 3);
            foreach (UIElement e in new UIElement[] { _nome, _preco, _ativo, remove }) Root.Children.Add(e);
        }

        /// <summary>Linha totalmente vazia é ignorada; preço inválido vira <paramref name="problem"/>.</summary>
        public OptionChoice? ToChoice(out string? problem)
        {
            problem = null;
            var nome = _nome.Text.Trim();
            var priceText = _preco.Text.Replace("R$", "").Trim();
            if (nome.Length == 0 && priceText.Length == 0) return null;
            if (nome.Length == 0) { problem = "Há um item com preço e sem descrição."; return null; }

            decimal price = 0;
            if (priceText.Length > 0 &&
                (!decimal.TryParse(priceText.Replace('.', ','), NumberStyles.Number, Pt, out price) || price < 0))
            {
                problem = $"Preço inválido em \"{nome}\".";
                return null;
            }

            return new OptionChoice { Nome = nome, Preco = price, Ativo = _ativo.IsChecked != false };
        }
    }
}
