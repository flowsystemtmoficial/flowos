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
}

public sealed class NavigationService : INavigationService
{
    public event Action<string>? Navigated;
    public string CurrentKey { get; private set; } = "Login";
    public object? Parameter { get; private set; }

    public void Navigate(string key, object? parameter = null)
    {
        CurrentKey = key;
        Parameter = parameter;
        Navigated?.Invoke(key);
    }
}

public interface IDialogService
{
    void Info(string message, string title = "GrillFlow");
    bool Confirm(string message, string title = "Confirmar");
    string? Prompt(string message, string title = "Entrada", string defaultValue = "");
    void ShowReceiptPreview(string title, IEnumerable<string> lines);
    PaymentSelection? PickPayment(IReadOnlyList<PaymentMethod> methods, string title = "Pagamento");
    MenuItemEditorResult? EditMenuItem(GrillFlow.Core.Models.MenuItem? item = null);
    EmployeeEditorResult? EditEmployee(Employee? employee = null);
    Customer? PickCustomer(IReadOnlyList<Customer> customers);
    CustomerDraft? EditCustomer(string? prefillName, string? prefillPhone, CustomerDraft? existing = null);
    CustomerAddress? EditAddress(string? customerName = null);
    CaixaOpeningResult? EditCaixaOpening(string? operatorName, decimal? lastBalance, decimal defaultBalance = 100m);
}

public sealed record PaymentSelection(
    string PaymentMethodId,
    string PaymentMethodName,
    string PaymentType,
    bool IsOnCredit,
    decimal ServiceFee = 0,
    decimal Discount = 0);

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

    public string? Prompt(string message, string title = "Entrada", string defaultValue = "")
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
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
        string? result = null;
        var ok = new Button { Style = (Style)Application.Current.FindResource("PrimaryButton"), Content = "OK", Width = 80, Margin = new Thickness(0, 0, 8, 0), IsDefault = true };
        var cancel = new Button { Style = (Style)Application.Current.FindResource("GhostButton"), Content = "Cancelar", Width = 90, IsCancel = true };
        ok.Click += (_, _) => { result = box.Text; window.DialogResult = true; };
        cancel.Click += (_, _) => { window.DialogResult = false; };
        buttons.Children.Add(ok);
        buttons.Children.Add(cancel);
        panel.Children.Add(buttons);
        window.Content = panel;
        return window.ShowDialog() == true ? result : null;
    }

    public void ShowReceiptPreview(string title, IEnumerable<string> lines)
    {
        var body = string.Join(Environment.NewLine, lines);
        var window = new Window
        {
            Title = $"Prévia — {title}",
            Width = 460,
            Height = 640,
            WindowStartupLocation = WindowStartupLocation.CenterOwner,
            ResizeMode = ResizeMode.CanResize,
            Owner = Application.Current?.MainWindow,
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
            HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 12, 0, 0),
            IsCancel = true,
            IsDefault = true,
        };
        close.Click += (_, _) => window.Close();
        DockPanel.SetDock(close, Dock.Bottom);
        root.Children.Add(close);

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

    public MenuItemEditorResult? EditMenuItem(GrillFlow.Core.Models.MenuItem? item = null)
    {
        var window = new MenuItemEditorWindow(item)
        {
            Owner = Application.Current?.MainWindow,
        };
        return window.ShowDialog() == true ? window.Result : null;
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

    public CaixaOpeningResult? EditCaixaOpening(string? operatorName, decimal? lastBalance, decimal defaultBalance = 100m)
    {
        var window = new OpenCaixaWindow(operatorName, lastBalance, defaultBalance)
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
