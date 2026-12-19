using System.Windows;
using System.Windows.Controls;
using System.Windows.Media.Imaging;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using MenuItem = GrillFlow.Core.Models.MenuItem;

namespace GrillFlow.App.Views;

public sealed class MenuItemEditorResult
{
    public bool Saved { get; init; }
    public bool Deleted { get; init; }
    public string Nome { get; init; } = "";
    public string Categoria { get; init; } = "Geral";
    public string Descricao { get; init; } = "";
    public decimal Preco { get; init; }
    public string? ImagemUrl { get; init; }
    public bool Ativo { get; init; } = true;

    /// <summary>Variações e adicionais; sempre enviada (lista vazia limpa os grupos do item).</summary>
    public List<OptionGroup> OptionGroups { get; init; } = [];
}

/// <summary>Janela de criar/editar item do cardápio (mesmo fluxo visual do Prompt de categoria).</summary>
public partial class MenuItemEditorWindow : Window
{
    private readonly bool _canDelete;
    private string? _imagemUrl;

    public MenuItemEditorResult? Result { get; private set; }

    public MenuItemEditorWindow(MenuItem? item = null)
    {
        InitializeComponent();
        _canDelete = item != null;
        _imagemUrl = item?.ImagemUrl;
        Title = item == null ? "Novo item" : "Editar item";
        TitleText.Text = Title;
        NomeBox.Text = item?.Nome ?? "";
        CategoriaBox.Text = item?.Categoria ?? "Geral";
        DescricaoBox.Text = item?.Descricao ?? "";
        PrecoBox.Text = item == null ? "0" : item.Preco.ToString("0.##", System.Globalization.CultureInfo.InvariantCulture);
        AtivoBox.IsChecked = item?.Ativo ?? true;
        DeleteButton.Visibility = _canDelete ? Visibility.Visible : Visibility.Collapsed;
        foreach (var group in item?.OptionGroups ?? []) AddGroupRow(group);
        ApplyPhoto();
        NomeBox.Focus();
    }

    private void ApplyPhoto()
    {
        var url = MediaUrl.Normalize(_imagemUrl);
        if (url is null)
        {
            PhotoImage.Source = null;
            PhotoPlaceholder.Visibility = Visibility.Visible;
            return;
        }

        try
        {
            var bmp = new BitmapImage();
            bmp.BeginInit();
            bmp.UriSource = new Uri(url, UriKind.Absolute);
            bmp.DecodePixelWidth = 480;
            bmp.CacheOption = BitmapCacheOption.OnLoad;
            bmp.EndInit();
            if (bmp.CanFreeze) bmp.Freeze();
            PhotoImage.Source = bmp;
            PhotoPlaceholder.Visibility = Visibility.Collapsed;
        }
        catch
        {
            PhotoImage.Source = null;
            PhotoPlaceholder.Visibility = Visibility.Visible;
        }
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(NomeBox.Text))
        {
            ErrorText.Text = "Nome obrigatório";
            return;
        }

        var precoText = PrecoBox.Text.Trim().Replace(',', '.');
        if (!decimal.TryParse(precoText, System.Globalization.NumberStyles.Any,
                System.Globalization.CultureInfo.InvariantCulture, out var preco))
        {
            ErrorText.Text = "Preço inválido";
            return;
        }

        var groups = new List<OptionGroup>();
        foreach (var row in _rows)
        {
            var group = row.ToGroup(out var problem);
            if (problem != null)
            {
                ErrorText.Text = problem;
                return;
            }

            if (group != null) groups.Add(group);
        }

        Result = new MenuItemEditorResult
        {
            OptionGroups = groups,
            Saved = true,
            Nome = NomeBox.Text.Trim(),
            Categoria = string.IsNullOrWhiteSpace(CategoriaBox.Text) ? "Geral" : CategoriaBox.Text.Trim(),
            Descricao = DescricaoBox.Text.Trim(),
            Preco = preco,
            ImagemUrl = _imagemUrl,
            Ativo = AtivoBox.IsChecked == true,
        };
        DialogResult = true;
    }

    // ───────────── variações e adicionais ─────────────

    private readonly List<GroupRow> _rows = [];

    private void AddGroup_Click(object sender, RoutedEventArgs e) => AddGroupRow(null);

    private void AddGroupRow(OptionGroup? group)
    {
        var row = new GroupRow(group, r =>
        {
            _rows.Remove(r);
            GroupsPanel.Children.Remove(r.Root);
        });
        _rows.Add(row);
        GroupsPanel.Children.Add(row.Root);
    }

    /// <summary>Cartão de um grupo: nome, tipo, máximo, obrigatório e uma opção por linha ("Nome" ou "Nome; 5,00").</summary>
    private sealed class GroupRow
    {
        private static readonly System.Globalization.CultureInfo Pt = System.Globalization.CultureInfo.GetCultureInfo("pt-BR");

        private readonly TextBox _nome = new();
        private readonly ComboBox _tipo = new();
        private readonly TextBox _max = new() { Width = 46 };
        private readonly CheckBox _obrigatorio = new() { Content = "Obrigatório", Foreground = System.Windows.Media.Brushes.White };
        private readonly TextBox _opcoes = new()
        {
            AcceptsReturn = true, TextWrapping = TextWrapping.Wrap, MinHeight = 76,
            VerticalScrollBarVisibility = System.Windows.Controls.ScrollBarVisibility.Auto,
        };
        private readonly TextBlock _maxLabel = new() { Text = "Máx.", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(10, 0, 6, 0) };

        public Border Root { get; }

        public GroupRow(OptionGroup? group, Action<GroupRow> onRemove)
        {
            _tipo.Items.Add("Variação (escolha única)");
            _tipo.Items.Add("Adicional (várias opções)");
            _tipo.SelectedIndex = group is { IsVariation: true } ? 0 : 1;
            _tipo.SelectionChanged += (_, _) => ApplyType();

            _nome.Text = group?.Nome ?? "";
            _max.Text = group is { IsVariation: false, Max: > 0 } ? group.Max.ToString(Pt) : "";
            _obrigatorio.IsChecked = group?.Obrigatorio ?? false;
            _opcoes.Text = string.Join(Environment.NewLine, (group?.Opcoes ?? [])
                .Select(o => o.Preco > 0 ? $"{o.Nome}; {o.Preco.ToString("0.00", Pt)}" : o.Nome));

            var top = new Grid { Margin = new Thickness(0, 0, 0, 6) };
            top.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            top.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            _nome.Margin = new Thickness(0, 0, 8, 0);
            _nome.ToolTip = "Nome do grupo (ex.: Variações, Adicionais grátis)";
            top.Children.Add(_nome);
            var remove = new Button
            {
                Content = "✕", Width = 30, Foreground = System.Windows.Media.Brushes.IndianRed,
                Style = (Style)Application.Current.FindResource("GhostButton"), ToolTip = "Remover grupo",
            };
            remove.Click += (_, _) => onRemove(this);
            Grid.SetColumn(remove, 1);
            top.Children.Add(remove);

            var options = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 6) };
            options.Children.Add(_tipo);
            options.Children.Add(_maxLabel);
            options.Children.Add(_max);
            _obrigatorio.Margin = new Thickness(12, 0, 0, 0);
            _obrigatorio.VerticalAlignment = VerticalAlignment.Center;
            options.Children.Add(_obrigatorio);

            var stack = new StackPanel();
            stack.Children.Add(top);
            stack.Children.Add(options);
            stack.Children.Add(_opcoes);

            Root = new Border
            {
                Margin = new Thickness(0, 0, 0, 10),
                Padding = new Thickness(10),
                CornerRadius = new CornerRadius(8),
                BorderThickness = new Thickness(1),
                BorderBrush = new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromArgb(0x44, 0xFF, 0xFF, 0xFF)),
                Child = stack,
            };
            ApplyType();
        }

        private bool IsVariation => _tipo.SelectedIndex == 0;

        private void ApplyType()
        {
            var vis = IsVariation ? Visibility.Collapsed : Visibility.Visible;
            _max.Visibility = vis;
            _maxLabel.Visibility = vis;
            _opcoes.ToolTip = IsVariation
                ? "Uma por linha. Ex.:\n300ml; 10,00\n500ml; 13,00 (o preço substitui o do item)"
                : "Uma por linha. Ex.:\nGranola\nLeite condensado; 2,00 (soma ao preço)";
        }

        /// <summary>Converte o cartão em grupo. Grupo totalmente vazio é ignorado; dado inconsistente vira <paramref name="problem"/>.</summary>
        public OptionGroup? ToGroup(out string? problem)
        {
            problem = null;
            var nome = _nome.Text.Trim();
            var lines = _opcoes.Text.Split('\n', StringSplitOptions.RemoveEmptyEntries)
                .Select(l => l.Trim()).Where(l => l.Length > 0).ToList();
            if (nome.Length == 0 && lines.Count == 0) return null;
            if (nome.Length == 0)
            {
                problem = "Dê um nome ao grupo de opções.";
                return null;
            }

            var choices = new List<OptionChoice>();
            foreach (var line in lines)
            {
                var idx = line.LastIndexOf(';');
                var name = (idx >= 0 ? line[..idx] : line).Trim();
                var priceText = idx >= 0 ? line[(idx + 1)..].Replace("R$", "").Trim() : "";
                decimal price = 0;
                if (priceText.Length > 0 &&
                    (!decimal.TryParse(priceText.Replace('.', ','), System.Globalization.NumberStyles.Number, Pt, out price) || price < 0))
                {
                    problem = $"Preço inválido em \"{nome}\": {line}";
                    return null;
                }

                if (name.Length > 0) choices.Add(new OptionChoice { Nome = name, Preco = price });
            }

            if (choices.Count == 0)
            {
                problem = $"O grupo \"{nome}\" precisa de pelo menos uma opção.";
                return null;
            }

            var variation = IsVariation;
            var obrigatorio = variation ? _obrigatorio.IsChecked != false : _obrigatorio.IsChecked == true;
            int.TryParse(_max.Text.Trim(), out var max);
            if (variation) max = 1;
            else if (max <= 0 || max > choices.Count) max = choices.Count;

            return new OptionGroup
            {
                Nome = nome,
                Tipo = variation ? OptionGroup.VariationType : OptionGroup.AddonType,
                Obrigatorio = obrigatorio,
                Min = obrigatorio ? 1 : 0,
                Max = max,
                Opcoes = choices,
            };
        }
    }

    private void Delete_Click(object sender, RoutedEventArgs e)
    {
        if (MessageBox.Show(this, "Remover este item do cardápio?", "Confirmar",
                MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes)
            return;

        Result = new MenuItemEditorResult { Deleted = true };
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
