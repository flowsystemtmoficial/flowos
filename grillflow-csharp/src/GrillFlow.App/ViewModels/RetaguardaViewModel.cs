using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

public sealed partial class TableNumberItem : ObservableObject
{
    [ObservableProperty]
    private int number;

    public TableNumberItem(int number) => Number = number;
}

public sealed partial class RetaguardaViewModel : ViewModelBase
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private readonly PrinterSettingsService _printerSettings;
    private readonly PrintService _print;
    private readonly OrgSettingsService _orgSettings;
    private readonly BrandingService _branding;

    public ObservableCollection<Customer> Customers { get; } = new();
    public ObservableCollection<PaymentMethod> PaymentMethods { get; } = new();
    public ObservableCollection<Sector> Sectors { get; } = new();
    public ObservableCollection<TableNumberItem> TableLayout { get; } = new();
    public ObservableCollection<string> PrinterModes { get; } = new(["Windows", "EscPosTcp"]);

    [ObservableProperty]
    private decimal serviceFeePercent = 10;

    [ObservableProperty]
    private bool serviceFeeEnabled = true;

    [ObservableProperty]
    private int tableCount = 12;

    [ObservableProperty]
    private bool deliveryEnabled = true;

    [ObservableProperty]
    private string newTableNumberText = "";

    [ObservableProperty]
    private string printerMode = "Windows";

    [ObservableProperty]
    private string windowsPrinterName = "";

    [ObservableProperty]
    private string tcpHost = "127.0.0.1";

    [ObservableProperty]
    private int tcpPort = 9100;

    [ObservableProperty]
    private bool autoPrintKitchen = false;

    [ObservableProperty]
    private bool printRemoteOrders = true;

    public const string PrintOrderAsk = "Perguntar";
    public const string PrintOrderAlways = "Sempre imprimir";
    public const string PrintOrderNever = "Nunca imprimir";

    public ObservableCollection<string> PrintOrderModes { get; } = new([PrintOrderAsk, PrintOrderAlways, PrintOrderNever]);

    /// <summary>O que fazer ao registrar um pedido (diálogo "Venda Registrada!").</summary>
    [ObservableProperty]
    private string printOrderMode = PrintOrderAsk;

    private bool? PrintOrderOnCloseValue => PrintOrderMode switch
    {
        PrintOrderAlways => true,
        PrintOrderNever => false,
        _ => null,
    };

    public RetaguardaViewModel(
        GrillApiService api,
        IDialogService dialogs,
        OrgSettingsService orgSettings,
        PrinterSettingsService printerSettings,
        PrintService print,
        BrandingService branding)
    {
        _api = api;
        _dialogs = dialogs;
        _orgSettings = orgSettings;
        _printerSettings = printerSettings;
        _print = print;
        _branding = branding;
    }

    [RelayCommand]
    private async Task LoadAsync() => await RunBusyAsync(ReloadAsync);

    // RunBusyAsync ignora chamadas com a tela ocupada: quem já está dentro dele recarrega por aqui.
    private async Task ReloadAsync()
    {
        // Primeiro a impressora (arquivo local): sem rede, a tela não pode mostrar os valores padrão.
        LoadPrinterFields();

        var cfg = await _api.GetConfigAsync();
        if (cfg != null)
        {
            ServiceFeePercent = cfg.ServiceFeePercent;
            ServiceFeeEnabled = cfg.ServiceFeeEnabled;
            DeliveryEnabled = cfg.DeliveryEnabled;
            PaymentMethods.Clear();
            foreach (var p in cfg.PaymentMethods) PaymentMethods.Add(p);
            Sectors.Clear();
            foreach (var s in cfg.Sectors) Sectors.Add(s);

            var numbers = OrgSettingsService.NormalizeNumbers(cfg.TableNumbers, cfg.TableCount);
            ReplaceTableLayout(numbers);
            _orgSettings.Apply(numbers.Count, DeliveryEnabled, ServiceFeePercent, ServiceFeeEnabled, numbers);
        }
        Customers.Clear();
        foreach (var c in await _api.GetCustomersAsync()) Customers.Add(c);
    }

    private void LoadPrinterFields()
    {
        var ps = _printerSettings.Settings;
        PrinterMode = ps.Mode == global::GrillFlow.App.Services.PrinterMode.EscPosTcp ? "EscPosTcp" : "Windows";
        WindowsPrinterName = ps.WindowsPrinterName ?? "";
        TcpHost = ps.TcpHost;
        TcpPort = ps.TcpPort;
        AutoPrintKitchen = ps.AutoPrintKitchen;
        PrintRemoteOrders = ps.PrintRemoteOrders;
        PrintOrderMode = ps.PrintOrderOnClose switch
        {
            true => PrintOrderAlways,
            false => PrintOrderNever,
            _ => PrintOrderAsk,
        };
    }

    private void StorePrinterFields() => _printerSettings.Save(new PrinterSettings
    {
        Mode = string.Equals(PrinterMode, "EscPosTcp", StringComparison.OrdinalIgnoreCase)
            ? global::GrillFlow.App.Services.PrinterMode.EscPosTcp
            : global::GrillFlow.App.Services.PrinterMode.Windows,
        WindowsPrinterName = string.IsNullOrWhiteSpace(WindowsPrinterName) ? null : WindowsPrinterName.Trim(),
        TcpHost = string.IsNullOrWhiteSpace(TcpHost) ? "127.0.0.1" : TcpHost.Trim(),
        TcpPort = TcpPort <= 0 ? 9100 : TcpPort,
        AutoPrintKitchen = AutoPrintKitchen,
        PrintRemoteOrders = PrintRemoteOrders,
        PrintOrderOnClose = PrintOrderOnCloseValue,
    });

    [RelayCommand]
    private void SavePrinter()
    {
        try
        {
            StorePrinterFields();
            _dialogs.Info("Impressora salva neste computador.", "Impressão");
        }
        catch (Exception ex)
        {
            ErrorMessage = ex.Message;
        }
    }

    private void ReplaceTableLayout(IEnumerable<int> numbers)
    {
        TableLayout.Clear();
        foreach (var n in numbers)
            TableLayout.Add(new TableNumberItem(n));
        TableCount = TableLayout.Count;
    }

    private List<int> CurrentLayoutNumbers() =>
        OrgSettingsService.NormalizeNumbers(TableLayout.Select(t => t.Number), TableLayout.Count);

    [RelayCommand]
    private void AddTableNumber()
    {
        if (!int.TryParse(NewTableNumberText?.Trim(), out var n) || n < 1 || n > 999)
        {
            ErrorMessage = "Informe um número de mesa entre 1 e 999.";
            return;
        }
        if (TableLayout.Any(t => t.Number == n))
        {
            ErrorMessage = $"A mesa {n} já existe.";
            return;
        }
        TableLayout.Add(new TableNumberItem(n));
        TableCount = TableLayout.Count;
        NewTableNumberText = "";
        ErrorMessage = null;
    }

    [RelayCommand]
    private async Task RemoveTableNumberAsync(TableNumberItem? item)
    {
        if (item == null) return;
        if (TableLayout.Count <= 1)
        {
            ErrorMessage = "Mantenha ao menos uma mesa no salão.";
            return;
        }
        await RunBusyAsync(async () =>
        {
            if (await _api.IsTableBusyAsync(item.Number))
            {
                ErrorMessage = $"A mesa {item.Number} está ocupada. Feche a conta antes de remover.";
                return;
            }
            if (!_dialogs.Confirm($"Remover a mesa {item.Number} do salão?", "Remover mesa")) return;
            TableLayout.Remove(item);
            TableCount = TableLayout.Count;
        });
    }

    [RelayCommand]
    private async Task EditTableNumberAsync(TableNumberItem? item)
    {
        if (item == null) return;
        var from = item.Number;
        await RunBusyAsync(async () =>
        {
            if (await _api.IsTableBusyAsync(from))
            {
                ErrorMessage = $"A mesa {from} está ocupada. Feche a conta antes de alterar o número.";
                return;
            }
            var text = _dialogs.Prompt(
                $"Novo número para a mesa {from}:",
                "Alterar número da mesa",
                from.ToString());
            if (string.IsNullOrWhiteSpace(text)) return;
            if (!int.TryParse(text.Trim(), out var to) || to < 1 || to > 999)
            {
                ErrorMessage = "Número inválido (use 1–999).";
                return;
            }
            if (to == from) return;
            if (TableLayout.Any(t => t.Number == to))
            {
                ErrorMessage = $"A mesa {to} já existe.";
                return;
            }

            item.Number = to;
            var numbers = CurrentLayoutNumbers();
            ReplaceTableLayout(numbers);
            await _api.UpdateConfigAsync(new
            {
                tableNumbers = numbers,
                tableCount = numbers.Count,
                serviceFeePercent = ServiceFeePercent,
                serviceFeeEnabled = ServiceFeeEnabled,
                deliveryEnabled = DeliveryEnabled,
            });
            _orgSettings.Apply(numbers.Count, DeliveryEnabled, ServiceFeePercent, ServiceFeeEnabled, numbers);
            ErrorMessage = null;
            _dialogs.Info($"Mesa {from} agora é a mesa {to}.");
        });
    }

    [RelayCommand]
    private async Task SaveConfigAsync() => await RunBusyAsync(async () =>
    {
        StorePrinterFields();
        var numbers = CurrentLayoutNumbers();
        if (numbers.Count == 0)
        {
            ErrorMessage = "Adicione ao menos uma mesa.";
            return;
        }
        ReplaceTableLayout(numbers);
        await _api.UpdateConfigAsync(new
        {
            serviceFeePercent = ServiceFeePercent,
            serviceFeeEnabled = ServiceFeeEnabled,
            tableCount = numbers.Count,
            tableNumbers = numbers,
            deliveryEnabled = DeliveryEnabled,
        });
        _orgSettings.Apply(numbers.Count, DeliveryEnabled, ServiceFeePercent, ServiceFeeEnabled, numbers);
        _dialogs.Info($"Layout salvo.\n\n{numbers.Count} mesa(s): {string.Join(", ", numbers)}");
    });

    [RelayCommand]
    private void TestPrint()
    {
        try
        {
            StorePrinterFields();
            _print.TestPrint();
        }
        catch (Exception ex)
        {
            ErrorMessage = ex.Message;
        }
    }

    [RelayCommand]
    private void PreviewConsumptionReceipt()
    {
        var store = string.IsNullOrWhiteSpace(_branding.AppName) ? "GrillFlow" : _branding.AppName;
        var receipt = PrintService.SampleConsumptionReceipt(store);
        _dialogs.ShowReceiptPreview(
            "Fechamento de mesa",
            ConsumptionReceiptFormatter.BuildLines(receipt));
    }

    [RelayCommand]
    private void PreviewKitchenTicket()
    {
        _dialogs.ShowReceiptPreview(
            "Ticket de cozinha",
            PrintService.SampleKitchenTicket());
    }

    [RelayCommand]
    private async Task AddCustomerAsync()
    {
        var name = _dialogs.Prompt("Nome do cliente:");
        if (string.IsNullOrWhiteSpace(name)) return;
        var phone = _dialogs.Prompt("Telefone:", defaultValue: "");
        await RunBusyAsync(async () =>
        {
            await _api.CreateCustomerAsync(new { name, phone });
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task AddPaymentMethodAsync()
    {
        var name = _dialogs.Prompt("Método de pagamento:");
        if (string.IsNullOrWhiteSpace(name)) return;
        await RunBusyAsync(async () =>
        {
            await _api.CreatePaymentMethodAsync(name);
            await ReloadAsync();
        });
    }

    [RelayCommand]
    private async Task AddSectorAsync()
    {
        var name = _dialogs.Prompt("Setor:");
        if (string.IsNullOrWhiteSpace(name)) return;
        await RunBusyAsync(async () =>
        {
            await _api.CreateSectorAsync(name);
            await ReloadAsync();
        });
    }
}
