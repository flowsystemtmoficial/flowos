using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Markup;
using System.Windows.Media;
using GrillFlow.Core.Models;
using MenuItem = GrillFlow.Core.Models.MenuItem;

namespace GrillFlow.App.Views;

/// <summary>O que o operador escolheu na janela de opções do item.</summary>
public sealed record ItemOptionsResult(IReadOnlyList<ChosenOption> Options, string? Note, int Qty);

/// <summary>
/// Janela do botão de lista do produto: variações (escolha única), adicionais (até o máximo do grupo),
/// observação e quantidade, com o total atualizado na hora. Montada em código para seguir o tema do app.
/// </summary>
public sealed class ItemOptionsWindow : Window
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    private static readonly Brush Accent = new SolidColorBrush(Color.FromRgb(0xFF, 0x6A, 0x00));
    private static readonly Brush Idle = new SolidColorBrush(Color.FromRgb(0x1A, 0x1B, 0x22));
    private static readonly Brush Edge = new SolidColorBrush(Color.FromArgb(0x55, 0xFF, 0xFF, 0xFF));
    private static readonly Brush Muted = new SolidColorBrush(Color.FromRgb(0x9A, 0xA0, 0xA6));

    private const string ChipTemplate =
        "<ControlTemplate xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' TargetType='ToggleButton'>" +
        "<Border Background='{TemplateBinding Background}' BorderBrush='{TemplateBinding BorderBrush}' BorderThickness='1' " +
        "CornerRadius='6' Padding='14,9'><ContentPresenter HorizontalAlignment='Center' VerticalAlignment='Center'/></Border>" +
        "</ControlTemplate>";

    private sealed class GroupState
    {
        public required OptionGroup Group { get; init; }
        public required List<(ToggleButton Button, OptionChoice Choice)> Chips { get; init; }
        public required TextBlock Hint { get; init; }
    }

    private readonly MenuItem _item;
    private readonly List<GroupState> _groups = [];
    private readonly TextBox _noteBox = new();
    private readonly TextBlock _error = new();
    private readonly TextBlock _qtyText = new();
    private readonly TextBlock _totalText = new();
    private int _qty = 1;

    public ItemOptionsResult? Result { get; private set; }

    public ItemOptionsWindow(MenuItem item, string? initialNote = null)
    {
        _item = item;
        Title = "Opções do item";
        Width = 760;
        Height = Math.Min(720, Math.Max(430, 330 + item.OptionGroups.Count * 110));
        MinWidth = 560;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        ResizeMode = ResizeMode.CanResize;
        Owner = Application.Current?.MainWindow;
        Background = new SolidColorBrush(Color.FromRgb(0x0B, 0x0C, 0x10));
        Foreground = new SolidColorBrush(Color.FromRgb(0xF5, 0xF5, 0xF5));
        FontFamily = new FontFamily("Segoe UI Variable Display, Segoe UI");

        var root = new DockPanel { Margin = new Thickness(18) };

        // Rodapé: nome, quantidade, total e botões.
        var footer = new Grid { Margin = new Thickness(0, 14, 0, 0) };
        footer.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        footer.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        footer.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        footer.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        footer.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

        var name = new TextBlock
        {
            Text = item.Nome, FontSize = 20, FontWeight = FontWeights.Bold,
            VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis,
        };
        Grid.SetColumn(name, 0);
        footer.Children.Add(name);

        var qtyPanel = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
        qtyPanel.Children.Add(SmallButton("−", () => SetQty(_qty - 1)));
        _qtyText.Width = 44;
        _qtyText.TextAlignment = TextAlignment.Center;
        _qtyText.FontSize = 16;
        _qtyText.VerticalAlignment = VerticalAlignment.Center;
        qtyPanel.Children.Add(_qtyText);
        qtyPanel.Children.Add(SmallButton("+", () => SetQty(_qty + 1)));
        Grid.SetColumn(qtyPanel, 1);
        footer.Children.Add(qtyPanel);

        _totalText.FontSize = 22;
        _totalText.FontWeight = FontWeights.Bold;
        _totalText.Foreground = new SolidColorBrush(Color.FromRgb(0xFF, 0xB3, 0x00));
        _totalText.HorizontalAlignment = HorizontalAlignment.Right;
        _totalText.VerticalAlignment = VerticalAlignment.Center;
        Grid.SetColumn(_totalText, 2);
        footer.Children.Add(_totalText);

        var buttons = new Grid { Margin = new Thickness(0, 12, 0, 0) };
        buttons.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        buttons.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        var back = new Button
        {
            Content = "VOLTAR", Height = 40, Margin = new Thickness(0, 0, 6, 0), IsCancel = true,
            Style = (Style)Application.Current.FindResource("GhostButton"),
        };
        back.Click += (_, _) => DialogResult = false;
        var save = new Button
        {
            Content = "SALVAR", Height = 40, Margin = new Thickness(6, 0, 0, 0), IsDefault = true,
            Style = (Style)Application.Current.FindResource("BlueButton"),
        };
        save.Click += (_, _) => Save();
        Grid.SetColumn(save, 1);
        buttons.Children.Add(back);
        buttons.Children.Add(save);
        Grid.SetRow(buttons, 1);
        Grid.SetColumnSpan(buttons, 3);
        footer.Children.Add(buttons);

        _error.Foreground = new SolidColorBrush(Color.FromRgb(0xFF, 0xB3, 0x00));
        _error.TextWrapping = TextWrapping.Wrap;
        _error.Margin = new Thickness(0, 10, 0, 0);

        var bottom = new StackPanel();
        bottom.Children.Add(_error);
        bottom.Children.Add(footer);
        DockPanel.SetDock(bottom, Dock.Bottom);
        root.Children.Add(bottom);

        // Corpo: grupos de opções + observação.
        var body = new StackPanel();
        foreach (var group in item.OptionGroups.Where(g => g.Opcoes.Count > 0))
            body.Children.Add(BuildGroup(group));

        body.Children.Add(new TextBlock
        {
            Text = $"OBSERVAÇÕES PARA {item.Nome.ToUpper(Pt)}", FontWeight = FontWeights.Bold, FontSize = 12,
            Margin = new Thickness(0, 6, 0, 6),
        });
        _noteBox.Text = initialNote ?? "";
        _noteBox.AcceptsReturn = true;
        _noteBox.TextWrapping = TextWrapping.Wrap;
        _noteBox.MinHeight = 64;
        _noteBox.VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
        body.Children.Add(_noteBox);

        root.Children.Add(new ScrollViewer
        {
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            Content = body,
        });

        Content = root;
        Refresh();
        Loaded += (_, _) => { if (_groups.Count == 0) _noteBox.Focus(); };
    }

    private UIElement BuildGroup(OptionGroup group)
    {
        var panel = new StackPanel { Margin = new Thickness(0, 0, 0, 14) };
        var header = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 6) };
        header.Children.Add(new TextBlock { Text = group.Nome.ToUpper(Pt), FontWeight = FontWeights.Bold, FontSize = 12 });
        var hint = new TextBlock { FontSize = 10, Foreground = Muted, Margin = new Thickness(8, 2, 0, 0) };
        header.Children.Add(hint);
        panel.Children.Add(header);

        var wrap = new WrapPanel();
        var chips = new List<(ToggleButton, OptionChoice)>();
        var template = (ControlTemplate)XamlReader.Parse(ChipTemplate);
        foreach (var choice in group.Opcoes)
        {
            var chip = new ToggleButton
            {
                Template = template,
                Margin = new Thickness(0, 0, 8, 8),
                MinWidth = 120,
                Cursor = System.Windows.Input.Cursors.Hand,
                Content = ChipLabel(group, choice),
            };
            chips.Add((chip, choice));
            chip.Click += (_, _) => OnChipClicked(group, chip);
            wrap.Children.Add(chip);
        }

        panel.Children.Add(wrap);
        _groups.Add(new GroupState { Group = group, Chips = chips, Hint = hint });

        // Variação obrigatória já nasce com a primeira opção marcada (o operador só troca).
        if (group.IsVariation && group.EffectiveMin > 0)
            chips[0].Item1.IsChecked = true;
        return panel;
    }

    private static string ChipLabel(OptionGroup group, OptionChoice choice)
    {
        if (choice.Preco <= 0) return choice.Nome.ToUpper(Pt);
        var price = choice.Preco.ToString("C", Pt);
        return group.IsVariation ? $"{choice.Nome.ToUpper(Pt)}  {price}" : $"{choice.Nome.ToUpper(Pt)}  +{price}";
    }

    private void OnChipClicked(OptionGroup group, ToggleButton clicked)
    {
        var state = _groups.First(g => ReferenceEquals(g.Group, group));
        _error.Text = "";

        if (group.IsVariation)
        {
            if (clicked.IsChecked == true)
            {
                foreach (var (b, _) in state.Chips.Where(c => !ReferenceEquals(c.Button, clicked))) b.IsChecked = false;
            }
            else if (group.EffectiveMin > 0)
            {
                clicked.IsChecked = true; // variação obrigatória: não deixa ficar sem escolha
            }
        }
        else if (clicked.IsChecked == true && state.Chips.Count(c => c.Button.IsChecked == true) > group.EffectiveMax)
        {
            clicked.IsChecked = false;
            _error.Text = $"\"{group.Nome}\": máximo de {group.EffectiveMax} opções.";
        }

        Refresh();
    }

    private IReadOnlyList<ChosenOption> CurrentSelection() =>
        _groups
            .SelectMany(g => g.Chips
                .Where(c => c.Button.IsChecked == true)
                .Select(c => new ChosenOption
                {
                    Grupo = g.Group.Nome, Nome = c.Choice.Nome, Preco = c.Choice.Preco, Tipo = g.Group.Tipo,
                }))
            .ToList();

    private void Refresh()
    {
        foreach (var g in _groups)
        {
            foreach (var (button, _) in g.Chips)
            {
                var on = button.IsChecked == true;
                button.Background = on ? Accent : Idle;
                button.BorderBrush = on ? Accent : Edge;
                button.Foreground = Brushes.White;
                button.FontWeight = on ? FontWeights.SemiBold : FontWeights.Normal;
            }

            g.Hint.Text = g.Group.IsVariation
                ? (g.Group.EffectiveMin > 0 ? "(escolha uma)" : "(opcional)")
                : g.Group.EffectiveMin > 0
                    ? $"(escolha de {g.Group.EffectiveMin} a {g.Group.EffectiveMax})"
                    : $"(máximo de {g.Group.EffectiveMax} opções)";
        }

        _qtyText.Text = _qty.ToString(Pt);
        _totalText.Text = (MenuOptionRules.UnitPrice(_item.Preco, CurrentSelection()) * _qty).ToString("C", Pt);
    }

    private void SetQty(int value)
    {
        _qty = Math.Clamp(value, 1, 99);
        Refresh();
    }

    private void Save()
    {
        var counts = _groups
            .GroupBy(g => g.Group.Nome)
            .ToDictionary(x => x.Key, x => x.Sum(g => g.Chips.Count(c => c.Button.IsChecked == true)));
        var problem = MenuOptionRules.Validate(_groups.Select(g => g.Group), counts);
        if (problem != null)
        {
            _error.Text = problem;
            return;
        }

        var note = string.IsNullOrWhiteSpace(_noteBox.Text) ? null : _noteBox.Text.Trim();
        Result = new ItemOptionsResult(CurrentSelection(), note, _qty);
        DialogResult = true;
    }

    private static Button SmallButton(string text, Action onClick)
    {
        var b = new Button
        {
            Content = text, Width = 32, Height = 32, FontSize = 16,
            Style = (Style)Application.Current.FindResource("GhostButton"),
        };
        b.Click += (_, _) => onClick();
        return b;
    }
}
