using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using GrillFlow.App.ViewModels;
using GrillFlow.App.Views;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Services;

public interface INavigationService
{
    event Action<string>? Navigated;
    string CurrentKey { get; }
    void Navigate(string key, object? parameter = null);
    object? Parameter { get; }

    /// <summary>Tela com trabalho não salvo se registra aqui; devolve false para ficar onde está.</summary>
    Func<Task<bool>>? LeaveGuard { get; set; }
}

public sealed class NavigationService : INavigationService
{
    public event Action<string>? Navigated;
    public string CurrentKey { get; private set; } = "Login";
    public object? Parameter { get; private set; }
    public Func<Task<bool>>? LeaveGuard { get; set; }

    public void Navigate(string key, object? parameter = null)
    {
        CurrentKey = key;
        Parameter = parameter;
        Navigated?.Invoke(key);
    }
}

public sealed record NewComandaDraft(string? CustomerName, int? TableNumber);

public interface IDialogService
{
    void Info(string message, string title = "GrillFlow");
    bool Confirm(string message, string title = "Confirmar");

    /// <summary>Itens não enviados: enviar, descartar ou continuar (também ao fechar a janela do aviso).</summary>
    UnsentChoice AskUnsentItems(string message, string sendLabel, string discardLabel, string keepLabel);
    string? Prompt(string message, string title = "Entrada", string defaultValue = "", string confirmLabel = "OK");

    /// <summary>Escolhe uma opção da lista ou digita outra (combo editável); null se cancelou.</summary>
    string? PickOrType(string message, string title, IReadOnlyList<string> options, string? defaultValue = null);
    /// <summary>Prévia do cupom. Com <paramref name="canPrint"/>, mostra "Imprimir" e devolve true se for para imprimir.</summary>
    bool ShowReceiptPreview(string title, IEnumerable<string> lines, bool canPrint = false);
    PaymentSelection? PickPayment(IReadOnlyList<PaymentMethod> methods, string title = "Pagamento");
    MenuItemEditorResult? EditMenuItem(GrillFlow.Core.Models.MenuItem? item, IReadOnlyList<string> categorias,
        Func<byte[], string, Task<string>> uploadPhoto, IReadOnlyList<OptionGroupDef> grupos,
        IReadOnlyList<GrillFlow.Core.Models.MenuItem> products, Func<OptionGroupDef, Task<string>> saveGroup);

    /// <summary>Editor de grupo de opções global; devolve null se cancelado.</summary>
    OptionGroupDef? EditOptionGroup(OptionGroupDef? existing, string defaultTipo, IReadOnlyList<GrillFlow.Core.Models.MenuItem> products);

    /// <summary>Diálogo de grupo de ingrediente (descrição, subgrupo de, compõe CMV); null se cancelou.</summary>
    IngredientGroupEditorResult? EditIngredientGroup(IngredientGroup? existing, string? parentId, IReadOnlyList<IngredientGroupRow> options);

    /// <summary>Cadastro manual de nota de entrada (ou NF-e importada, já preenchida); null se cancelou.</summary>
    StockEntryEditorResult? EditStockEntry(IReadOnlyList<Supplier> suppliers, IReadOnlyList<Ingredient> ingredients, NfeData? import = null);

    /// <summary>Modal de ordem de compra (nova ou rascunho existente); null se cancelou.</summary>
    PurchaseOrderEditorResult? EditPurchaseOrder(IReadOnlyList<Supplier> suppliers, IReadOnlyList<Ingredient> ingredients, PurchaseOrder? order = null, PurchaseOrderDetail? existing = null);

    /// <summary>Escolhe o arquivo .xml da NF-e; null se cancelou.</summary>
    string? PickNfeFile();

    /// <summary>Lista de entregadores com Selecionar / Sel. e imprimir; null se cancelou.</summary>
    DriverSelection? PickDriver(IReadOnlyList<Driver> drivers, string? current = null);

    /// <summary>Janela de variações, adicionais, observação e quantidade do item; null se cancelou.</summary>
    ItemOptionsResult? PickItemOptions(GrillFlow.Core.Models.MenuItem item, string? note = null);

    /// <summary>"Nova comanda": nome e mesa opcionais; null se cancelou.</summary>
    NewComandaDraft? AskNewComanda(IReadOnlyList<int> tables);

    /// <summary>"Venda registrada! Deseja imprimir?"; ESC conta como não imprimir.</summary>
    OrderPrintChoice? AskPrintOrder(string title = "Venda Registrada!", string? subtitle = null);
    EmployeeEditorResult? EditEmployee(Employee? employee = null);
    Customer? PickCustomer(IReadOnlyList<Customer> customers);
    CustomerDraft? EditCustomer(string? prefillName, string? prefillPhone, CustomerDraft? existing = null);
    CustomerAddress? EditAddress(string? customerName = null);
    CaixaOpeningResult? EditCaixaOpening(string? operatorName, decimal? lastBalance);

    /// <summary>Pede um PIN de 4 a 6 números, digitado duas vezes; null se pulou.</summary>
    string? CreatePin(string operatorName);

    /// <summary>Retirada ou reforço da frente de caixa; null se cancelou.</summary>
    CaixaMovementResult? EditCaixaMovement(
        CaixaMovementKind kind, string? operatorName, decimal currentBalance, IReadOnlyList<CaixaTransferTarget>? targets = null);

    /// <summary>Conferência por forma de pagamento + observação; null se cancelou.</summary>
    CaixaClosingResult? EditCaixaClosing(string? operatorName, CaixaClosingPreview preview);
}

public enum UnsentChoice { Keep, Send, Discard }

public sealed record PaymentSelection(
    string PaymentMethodId,
    string PaymentMethodName,
    string PaymentType,
    bool IsOnCredit,
    decimal ServiceFee = 0,
    decimal Discount = 0);

/// <summary>Entregador escolhido; <paramref name="IsNew"/> = digitado na hora (ainda não cadastrado).</summary>
public sealed record DriverSelection(string Name, bool Print, bool IsNew = false);

public sealed class DialogService : IDialogService
{
    private sealed record CustomerRow(Customer Customer, string Label);

    private readonly GrillApiService _api;

    public DialogService(GrillApiService api) => _api = api;
    public void Info(string message, string title = "GrillFlow") =>
        MessageBox.Show(message, title, MessageBoxButton.OK, MessageBoxImage.Information);

    public bool Confirm(string message, string title = "Confirmar") =>
        MessageBox.Show(message, title, MessageBoxButton.YesNo, MessageBoxImage.Question)
        == MessageBoxResult.Yes;

    public UnsentChoice AskUnsentItems(string message, string sendLabel, string discardLabel, string keepLabel)
    {
        var window = new Window
        {
            Title = "Itens não enviados",
            Width = 440,
            SizeToContent = SizeToContent.Height,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            ResizeMode = ResizeMode.NoResize,
            Owner = Application.Current?.MainWindow,
            Background = new SolidColorBrush(Color.FromRgb(0x12, 0x12, 0x16)),
        };
        var panel = new StackPanel { Margin = new Thickness(16) };
        panel.Children.Add(new TextBlock
        {
            Text = message,
            Foreground = Brushes.White,
            FontSize = 14,
            Margin = new Thickness(0, 0, 0, 12),
            TextWrapping = TextWrapping.Wrap,
        });

        var result = UnsentChoice.Keep;
        Button Add(string label, string style, UnsentChoice choice)
        {
            var button = new Button
            {
                Style = (Style)Application.Current.FindResource(style),
                Content = label,
                Height = 40,
                Margin = new Thickness(0, 0, 0, 8),
            };
            button.Click += (_, _) => { result = choice; window.DialogResult = true; };
            panel.Children.Add(button);
            return button;
        }

        Add(sendLabel, "PrimaryButton", UnsentChoice.Send).IsDefault = true;
        Add(discardLabel, "GhostButton", UnsentChoice.Discard);
        Add(keepLabel, "GhostButton", UnsentChoice.Keep).IsCancel = true;

        window.Content = panel;
        window.ShowDialog();
        return result;
    }

    public string? PickOrType(string message, string title, IReadOnlyList<string> options, string? defaultValue = null)
    {
        var window = new Window
        {
            Title = title,
            Width = 420,
            Height = 190,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            ResizeMode = ResizeMode.NoResize,
            Owner = Application.Current?.MainWindow,
            Background = new SolidColorBrush(Color.FromRgb(0x12, 0x12, 0x16)),
        };
        var panel = new StackPanel { Margin = new Thickness(16) };
        panel.Children.Add(new TextBlock
        {
            Text = message,
            Foreground = Brushes.White,
            Margin = new Thickness(0, 0, 0, 8),
            TextWrapping = TextWrapping.Wrap,
        });
        var combo = new ComboBox { IsEditable = true, ItemsSource = options, Margin = new Thickness(0, 0, 0, 12) };
        combo.Text = defaultValue ?? (options.Count > 0 ? options[0] : "");
        panel.Children.Add(combo);
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
        string? result = null;
        var ok = new Button { Style = (Style)Application.Current.FindResource("PrimaryButton"), Content = "OK", Width = 80, Margin = new Thickness(0, 0, 8, 0), IsDefault = true };
        var cancel = new Button { Style = (Style)Application.Current.FindResource("GhostButton"), Content = "Cancelar", Width = 90, IsCancel = true };
        ok.Click += (_, _) => { result = combo.Text; window.DialogResult = true; };
        cancel.Click += (_, _) => { window.DialogResult = false; };
        buttons.Children.Add(ok);
        buttons.Children.Add(cancel);
        panel.Children.Add(buttons);
        window.Content = panel;
        return window.ShowDialog() == true ? result : null;
    }

    public string? Prompt(string message, string title = "Entrada", string defaultValue = "", string confirmLabel = "OK")
    {
        var window = new Window
        {
            Title = title,
            Width = 420,
            Height = 180,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            ResizeMode = ResizeMode.NoResize,
            Owner = Application.Current?.MainWindow,
            Background = new SolidColorBrush(Color.FromRgb(0x12, 0x12, 0x16)),
        };
        var panel = new StackPanel { Margin = new Thickness(16) };
        panel.Children.Add(new TextBlock
        {
            Text = message,
            Foreground = Brushes.White,
            Margin = new Thickness(0, 0, 0, 8),
            TextWrapping = TextWrapping.Wrap,
        });
        var box = new TextBox { Text = defaultValue, Margin = new Thickness(0, 0, 0, 12) };
        panel.Children.Add(box);
        // Cursor já no campo, com a sugestão selecionada: Enter confirma, digitar substitui.
        box.Loaded += (_, _) =>
        {
            box.Focus();
            box.SelectAll();
        };
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
        string? result = null;
        var ok = new Button { Style = (Style)Application.Current.FindResource("PrimaryButton"), Content = confirmLabel, MinWidth = 80, Margin = new Thickness(0, 0, 8, 0), IsDefault = true };
        var cancel = new Button { Style = (Style)Application.Current.FindResource("GhostButton"), Content = "Cancelar", Width = 90, IsCancel = true };
        ok.Click += (_, _) => { result = box.Text; window.DialogResult = true; };
        cancel.Click += (_, _) => { window.DialogResult = false; };
        buttons.Children.Add(ok);
        buttons.Children.Add(cancel);
        panel.Children.Add(buttons);
        window.Content = panel;
        return window.ShowDialog() == true ? result : null;
    }

    public NewComandaDraft? AskNewComanda(IReadOnlyList<int> tables)
    {
        var window = new Window
        {
            Title = "Nova comanda",
            Width = 420,
            SizeToContent = SizeToContent.Height,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            ResizeMode = ResizeMode.NoResize,
            Owner = Application.Current?.MainWindow,
            Background = new SolidColorBrush(Color.FromRgb(0x12, 0x12, 0x16)),
        };
        var panel = new StackPanel { Margin = new Thickness(16) };
        TextBlock Caption(string text) => new() { Text = text, Foreground = Brushes.White, Margin = new Thickness(0, 0, 0, 6) };

        panel.Children.Add(Caption("Nome do cliente (opcional)"));
        var name = new TextBox { MaxLength = 120, Margin = new Thickness(0, 0, 0, 12) };
        name.Loaded += (_, _) => name.Focus();
        panel.Children.Add(name);

        panel.Children.Add(Caption("Mesa (opcional)"));
        var table = new ComboBox { Margin = new Thickness(0, 0, 0, 16), MinHeight = 32 };
        table.Items.Add("Sem mesa");
        foreach (var number in tables) table.Items.Add($"Mesa {number}");
        table.SelectedIndex = 0;
        panel.Children.Add(table);

        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
        NewComandaDraft? result = null;
        var ok = new Button { Style = (Style)Application.Current.FindResource("PrimaryButton"), Content = "Abrir comanda", MinWidth = 120, Margin = new Thickness(0, 0, 8, 0), IsDefault = true };
        var cancel = new Button { Style = (Style)Application.Current.FindResource("GhostButton"), Content = "Cancelar", Width = 90, IsCancel = true };
        ok.Click += (_, _) =>
        {
            result = new NewComandaDraft(
                string.IsNullOrWhiteSpace(name.Text) ? null : name.Text.Trim(),
                table.SelectedIndex > 0 ? tables[table.SelectedIndex - 1] : null);
            window.DialogResult = true;
        };
        buttons.Children.Add(ok);
        buttons.Children.Add(cancel);
        panel.Children.Add(buttons);
        window.Content = panel;
        return window.ShowDialog() == true ? result : null;
    }

    public bool ShowReceiptPreview(string title, IEnumerable<string> lines, bool canPrint = false)
    {
        var body = string.Join(Environment.NewLine, lines);
        var window = new Window
        {
            Title = $"Prévia — {title}",
            Width = 460,
            Height = 640,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            ResizeMode = ResizeMode.CanResize,
            // Sobre a janela ativa: os detalhes de garçom/entregador são janelas próprias.
            Owner = Application.Current?.Windows.OfType<Window>().FirstOrDefault(w => w.IsActive)
                    ?? Application.Current?.MainWindow,
            Background = new SolidColorBrush(Color.FromRgb(0x12, 0x12, 0x16)),
            MinWidth = 360,
            MinHeight = 420,
        };

        var root = new DockPanel { Margin = new Thickness(16) };
        var header = new StackPanel { Margin = new Thickness(0, 0, 0, 12) };
        header.Children.Add(new TextBlock
        {
            Text = "PRÉVIA DO CUPOM",
            FontSize = 11,
            FontWeight = FontWeights.Bold,
            Foreground = new SolidColorBrush(Color.FromRgb(0xFF, 0xB3, 0x00)),
        });
        header.Children.Add(new TextBlock
        {
            Text = title,
            FontSize = 18,
            FontWeight = FontWeights.Bold,
            Foreground = Brushes.White,
            Margin = new Thickness(0, 4, 0, 0),
        });
        header.Children.Add(new TextBlock
        {
            Text = "Como sai hoje na impressora (42 colunas, monoespaçado).",
            FontSize = 12,
            Foreground = new SolidColorBrush(Color.FromRgb(0x9E, 0x9E, 0xA8)),
            Margin = new Thickness(0, 4, 0, 0),
            TextWrapping = TextWrapping.Wrap,
        });
        DockPanel.SetDock(header, Dock.Top);
        root.Children.Add(header);

        var close = new Button
        {
            Style = (Style)Application.Current.FindResource("GhostButton"),
            Content = "Fechar",
            Width = 100,
            IsCancel = true,
            IsDefault = !canPrint,
        };
        close.Click += (_, _) => window.Close();
        var actions = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 12, 0, 0),
        };
        var confirmed = false;
        if (canPrint)
        {
            var print = new Button
            {
                Style = (Style)Application.Current.FindResource("PrimaryButton"),
                Content = "Imprimir",
                Width = 120,
                IsDefault = true,
            };
            print.Click += (_, _) => { confirmed = true; window.Close(); };
            window.Loaded += (_, _) => print.Focus();
            actions.Children.Add(print);
        }
        actions.Children.Add(close);
        DockPanel.SetDock(actions, Dock.Bottom);
        root.Children.Add(actions);

        var ticketBorder = new Border
        {
            Background = Brushes.White,
            CornerRadius = new CornerRadius(10),
            Padding = new Thickness(14),
        };
        var scroll = new ScrollViewer
        {
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            Content = new TextBox
            {
                Text = body,
                IsReadOnly = true,
                BorderThickness = new Thickness(0),
                Background = Brushes.Transparent,
                Foreground = Brushes.Black,
                FontFamily = new FontFamily("Consolas"),
                FontSize = 12,
                TextWrapping = TextWrapping.NoWrap,
                AcceptsReturn = true,
                VerticalScrollBarVisibility = ScrollBarVisibility.Disabled,
                HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled,
            },
        };
        ticketBorder.Child = scroll;
        root.Children.Add(ticketBorder);
        window.Content = root;
        window.ShowDialog();
        return confirmed;
    }

    public PaymentSelection? PickPayment(IReadOnlyList<PaymentMethod> methods, string title = "Pagamento")
    {
        var active = methods.Where(m => m.Active).ToList();
        if (active.Count == 0)
        {
            active =
            [
                new PaymentMethod { Id = "", Name = "Dinheiro", Type = "cash" },
                new PaymentMethod { Id = "", Name = "Pix", Type = "pix" },
                new PaymentMethod { Id = "", Name = "Cartão", Type = "card" },
                new PaymentMethod { Id = "", Name = "Fiado", Type = "credit_account" },
            ];
        }

        var window = new Window
        {
            Title = title,
            Width = 460,
            Height = 440,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            ResizeMode = ResizeMode.NoResize,
            Owner = Application.Current?.MainWindow,
            Background = new SolidColorBrush(Color.FromRgb(0x12, 0x12, 0x16)),
        };

        var panel = new StackPanel { Margin = new Thickness(16) };
        panel.Children.Add(new TextBlock
        {
            Text = "Selecione a forma de pagamento:",
            Foreground = Brushes.White,
            Margin = new Thickness(0, 0, 0, 12),
            FontWeight = FontWeights.SemiBold,
        });

        var list = new ListBox
        {
            Height = 180,
            Background = new SolidColorBrush(Color.FromRgb(0x1A, 0x1B, 0x22)),
            Foreground = Brushes.White,
            BorderBrush = new SolidColorBrush(Color.FromRgb(0xFF, 0x45, 0x00)),
            DisplayMemberPath = nameof(PaymentMethod.Name),
            ItemsSource = active,
            SelectedIndex = active.Count > 0 ? 0 : -1,
        };
        panel.Children.Add(list);

        panel.Children.Add(new TextBlock
        {
            Text = "Desconto (R$)",
            Foreground = new SolidColorBrush(Color.FromRgb(0x9A, 0xA0, 0xA6)),
            Margin = new Thickness(0, 12, 0, 4),
        });
        var discountBox = new TextBox { Text = "0", Margin = new Thickness(0, 0, 0, 4) };
        panel.Children.Add(discountBox);
        panel.Children.Add(new TextBlock
        {
            Text = "Opcional — abate do total antes de confirmar.",
            Foreground = new SolidColorBrush(Color.FromRgb(0x6B, 0x72, 0x80)),
            FontSize = 11,
            Margin = new Thickness(0, 0, 0, 8),
        });

        PaymentSelection? result = null;
        var buttons = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 12, 0, 0),
        };
        var ok = new Button { Style = (Style)Application.Current.FindResource("PrimaryButton"), Content = "Confirmar", Width = 100, Margin = new Thickness(0, 0, 8, 0), IsDefault = true };
        var cancel = new Button { Style = (Style)Application.Current.FindResource("GhostButton"), Content = "Cancelar", Width = 90, IsCancel = true };
        ok.Click += (_, _) =>
        {
            if (list.SelectedItem is not PaymentMethod pm) return;
            var discountText = (discountBox.Text ?? "0").Trim().Replace(',', '.');
            decimal.TryParse(discountText, System.Globalization.NumberStyles.Any,
                System.Globalization.CultureInfo.InvariantCulture, out var discount);
            if (discount < 0) discount = 0;
            result = new PaymentSelection(
                pm.Id,
                pm.Name,
                string.IsNullOrWhiteSpace(pm.Type) ? "other" : pm.Type,
                pm.IsOnCredit,
                ServiceFee: 0,
                Discount: discount);
            window.DialogResult = true;
        };
        cancel.Click += (_, _) => { window.DialogResult = false; };
        buttons.Children.Add(ok);
        buttons.Children.Add(cancel);
        panel.Children.Add(buttons);
        window.Content = panel;
        return window.ShowDialog() == true ? result : null;
    }

    public DriverSelection? PickDriver(IReadOnlyList<Driver> drivers, string? current = null)
    {
        var window = new Window
        {
            Title = "Seleção de entregador",
            Width = 520,
            Height = 520,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            ResizeMode = ResizeMode.NoResize,
            Owner = Application.Current?.MainWindow,
            Background = new SolidColorBrush(Color.FromRgb(0x12, 0x12, 0x16)),
        };
        var muted = new SolidColorBrush(Color.FromRgb(0x9A, 0xA0, 0xA6));

        var root = new DockPanel { Margin = new Thickness(16) };

        var cancel = new Button
        {
            Style = (Style)Application.Current.FindResource("GhostButton"),
            Content = "Cancelar",
            Width = 90,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 12, 0, 0),
            IsCancel = true,
        };
        DockPanel.SetDock(cancel, Dock.Bottom);
        root.Children.Add(cancel);

        // Digitar um nome que não está na lista (fica cadastrado para as próximas).
        var newPanel = new Grid { Margin = new Thickness(0, 12, 0, 0) };
        newPanel.ColumnDefinitions.Add(new ColumnDefinition());
        newPanel.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        newPanel.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var newBox = new TextBox { MaxLength = 60, Margin = new Thickness(0, 0, 8, 0), VerticalContentAlignment = VerticalAlignment.Center };
        var newSelect = new Button { Style = (Style)Application.Current.FindResource("PrimaryButton"), Content = "Selecionar", Margin = new Thickness(0, 0, 6, 0), Padding = new Thickness(10, 4, 10, 4) };
        var newPrint = new Button { Style = (Style)Application.Current.FindResource("GhostButton"), Content = "Sel. e imprimir", Padding = new Thickness(10, 4, 10, 4) };
        Grid.SetColumn(newBox, 0);
        Grid.SetColumn(newSelect, 1);
        Grid.SetColumn(newPrint, 2);
        newPanel.Children.Add(newBox);
        newPanel.Children.Add(newSelect);
        newPanel.Children.Add(newPrint);
        var newLabel = new TextBlock { Text = "Outro entregador (novo nome):", Foreground = muted, Margin = new Thickness(0, 12, 0, 0) };
        var newBlock = new StackPanel();
        newBlock.Children.Add(newLabel);
        newBlock.Children.Add(newPanel);
        DockPanel.SetDock(newBlock, Dock.Bottom);
        root.Children.Add(newBlock);

        var header = new StackPanel();
        header.Children.Add(new TextBlock
        {
            Text = "Seleção de entregador",
            Foreground = Brushes.White,
            FontWeight = FontWeights.SemiBold,
            FontSize = 16,
            Margin = new Thickness(0, 0, 0, 8),
        });
        var filter = new TextBox { Margin = new Thickness(0, 0, 0, 8) };
        header.Children.Add(filter);
        DockPanel.SetDock(header, Dock.Top);
        root.Children.Add(header);

        var rows = new StackPanel();
        root.Children.Add(new ScrollViewer
        {
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto,
            Content = rows,
        });

        DriverSelection? result = null;
        void Pick(string name, bool print, bool isNew)
        {
            result = new DriverSelection(name, print, isNew);
            window.DialogResult = true;
        }

        void Render()
        {
            rows.Children.Clear();
            var term = filter.Text.Trim();
            var shown = drivers
                .Where(d => term.Length == 0 || d.Name.Contains(term, StringComparison.CurrentCultureIgnoreCase))
                .ToList();
            if (shown.Count == 0)
            {
                rows.Children.Add(new TextBlock { Text = "Nenhum entregador encontrado.", Foreground = muted, Margin = new Thickness(0, 8, 0, 0) });
                return;
            }

            foreach (var d in shown)
            {
                var row = new Grid { Margin = new Thickness(0, 4, 0, 4) };
                row.ColumnDefinitions.Add(new ColumnDefinition());
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                var isCurrent = string.Equals(d.Name, current, StringComparison.CurrentCultureIgnoreCase);
                var name = new TextBlock
                {
                    Text = isCurrent ? d.Name + "  (atual)" : d.Name,
                    Foreground = Brushes.White,
                    VerticalAlignment = VerticalAlignment.Center,
                };
                var select = new Button { Style = (Style)Application.Current.FindResource("PrimaryButton"), Content = "Selecionar", Margin = new Thickness(0, 0, 6, 0), Padding = new Thickness(10, 4, 10, 4) };
                var selectPrint = new Button { Style = (Style)Application.Current.FindResource("GhostButton"), Content = "Sel. e imprimir", Padding = new Thickness(10, 4, 10, 4) };
                var captured = d.Name;
                select.Click += (_, _) => Pick(captured, false, false);
                selectPrint.Click += (_, _) => Pick(captured, true, false);
                Grid.SetColumn(select, 1);
                Grid.SetColumn(selectPrint, 2);
                row.Children.Add(name);
                row.Children.Add(select);
                row.Children.Add(selectPrint);
                rows.Children.Add(row);
            }
        }

        void PickNew(bool print)
        {
            var typed = System.Text.RegularExpressions.Regex.Replace(newBox.Text ?? "", @"\s+", " ").Trim();
            if (typed.Length == 0) return;
            var existing = drivers.FirstOrDefault(d => string.Equals(d.Name, typed, StringComparison.CurrentCultureIgnoreCase));
            Pick(existing?.Name ?? typed, print, existing == null);
        }

        filter.TextChanged += (_, _) => Render();
        newSelect.Click += (_, _) => PickNew(false);
        newPrint.Click += (_, _) => PickNew(true);
        cancel.Click += (_, _) => { window.DialogResult = false; };
        Render();

        window.Content = root;
        return window.ShowDialog() == true ? result : null;
    }

    public OptionGroupDef? EditOptionGroup(OptionGroupDef? existing, string defaultTipo, IReadOnlyList<GrillFlow.Core.Models.MenuItem> products)
    {
        var window = new OptionGroupEditorWindow(existing, defaultTipo, products)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }

    public MenuItemEditorResult? EditMenuItem(GrillFlow.Core.Models.MenuItem? item, IReadOnlyList<string> categorias,
        Func<byte[], string, Task<string>> uploadPhoto, IReadOnlyList<OptionGroupDef> grupos,
        IReadOnlyList<GrillFlow.Core.Models.MenuItem> products, Func<OptionGroupDef, Task<string>> saveGroup)
    {
        var window = new MenuItemEditorWindow(item, categorias, uploadPhoto, grupos, products, saveGroup)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }

    public IngredientGroupEditorResult? EditIngredientGroup(IngredientGroup? existing, string? parentId, IReadOnlyList<IngredientGroupRow> options)
    {
        var window = new IngredientGroupEditorWindow(existing, parentId, options)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }

    public StockEntryEditorResult? EditStockEntry(IReadOnlyList<Supplier> suppliers, IReadOnlyList<Ingredient> ingredients, NfeData? import = null)
    {
        var window = new StockEntryEditorWindow(suppliers, ingredients, import)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }

    public PurchaseOrderEditorResult? EditPurchaseOrder(IReadOnlyList<Supplier> suppliers, IReadOnlyList<Ingredient> ingredients, PurchaseOrder? order = null, PurchaseOrderDetail? existing = null)
    {
        var window = new PurchaseOrderEditorWindow(suppliers, ingredients, order, existing)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }

    public string? PickNfeFile()
    {
        var dialog = new Microsoft.Win32.OpenFileDialog
        {
            Title = "Importação de NF-e",
            Filter = "NF-e (*.xml)|*.xml",
        };
        return dialog.ShowDialog(Application.Current?.MainWindow) == true ? dialog.FileName : null;
    }

    public ItemOptionsResult? PickItemOptions(GrillFlow.Core.Models.MenuItem item, string? note = null)
    {
        var window = new ItemOptionsWindow(item, note);
        return window.ShowDialog() == true ? window.Result : null;
    }

    public OrderPrintChoice? AskPrintOrder(string title = "Venda Registrada!", string? subtitle = null)
    {
        var window = new OrderPrintPromptWindow(title, subtitle);
        window.ShowDialog();
        return window.Result;
    }

    public CustomerDraft? EditCustomer(string? prefillName, string? prefillPhone, CustomerDraft? existing = null)
    {
        var window = new CustomerEditorWindow(existing, prefillName, prefillPhone)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }

    public CustomerAddress? EditAddress(string? customerName = null)
    {
        var window = new AddressEditorWindow(customerName)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }

    public string? CreatePin(string operatorName)
    {
        var window = new CreatePinWindow(operatorName)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Pin : null;
    }

    public CaixaOpeningResult? EditCaixaOpening(string? operatorName, decimal? lastBalance)
    {
        var window = new OpenCaixaWindow(operatorName, lastBalance)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }

    public CaixaMovementResult? EditCaixaMovement(
        CaixaMovementKind kind, string? operatorName, decimal currentBalance, IReadOnlyList<CaixaTransferTarget>? targets = null)
    {
        var window = new CaixaMovementWindow(kind, operatorName, currentBalance, targets)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }

    public CaixaClosingResult? EditCaixaClosing(string? operatorName, CaixaClosingPreview preview)
    {
        var window = new CloseCaixaWindow(operatorName, preview)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }

    public Customer? PickCustomer(IReadOnlyList<Customer> customers)
    {
        var window = new Window
        {
            Title = "Escolha o cliente",
            Width = 460,
            Height = 420,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            ResizeMode = ResizeMode.NoResize,
            Owner = Application.Current?.MainWindow,
            Background = new SolidColorBrush(Color.FromRgb(0x12, 0x12, 0x16)),
        };

        var panel = new StackPanel { Margin = new Thickness(16) };
        panel.Children.Add(new TextBlock
        {
            Text = "Vários clientes encontrados:",
            Foreground = Brushes.White,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 0, 0, 10),
        });

        var rows = customers
            .Select(c => new CustomerRow(c, string.IsNullOrWhiteSpace(c.Phone) ? c.Name : $"{c.Name} — {c.Phone}"))
            .ToList();
        var list = new ListBox
        {
            Height = 270,
            Background = new SolidColorBrush(Color.FromRgb(0x1A, 0x1B, 0x22)),
            Foreground = Brushes.White,
            BorderBrush = new SolidColorBrush(Color.FromRgb(0xFF, 0x45, 0x00)),
            BorderThickness = new Thickness(1),
            DisplayMemberPath = "Label",
            ItemsSource = rows,
            SelectedIndex = 0,
        };
        panel.Children.Add(list);

        Customer? result = null;
        var buttons = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 12, 0, 0),
        };
        var ok = new Button { Content = "Selecionar", Width = 100, Margin = new Thickness(0, 0, 8, 0), IsDefault = true };
        var cancel = new Button { Content = "Cancelar", Width = 90, IsCancel = true };
        void Confirm()
        {
            if (list.SelectedItem is not CustomerRow row) return;
            result = row.Customer;
            window.DialogResult = true;
        }
        ok.Click += (_, _) => Confirm();
        list.MouseDoubleClick += (_, _) => Confirm();
        cancel.Click += (_, _) => window.DialogResult = false;
        buttons.Children.Add(ok);
        buttons.Children.Add(cancel);
        panel.Children.Add(buttons);
        window.Content = panel;
        return window.ShowDialog() == true ? result : null;
    }

    public EmployeeEditorResult? EditEmployee(Employee? employee = null)
    {
        var window = new EmployeeEditorWindow(employee, _api.CheckUsernameAsync)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
    }
}
