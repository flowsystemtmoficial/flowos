using GrillFlow.Core.Logging;
using System.IO;
using System.Net.Sockets;
using System.Printing;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Media;

namespace GrillFlow.App.Services;

public sealed record KitchenTicketLine(string Name, int Qty, string? Obs = null);

public sealed class PrintService
{
    private readonly PrinterSettingsService _printerSettings;

    public PrintService(PrinterSettingsService printerSettings) =>
        _printerSettings = printerSettings;

    public void PrintReceipt(string title, IEnumerable<string> lines) =>
        // Sem diálogo: neste PC muitas vezes não há impressora e o Windows abre tela vazia.
        PrintViaWindows(title, lines, showDialog: false);

    public void PrintConsumptionReceipt(ConsumptionReceipt receipt)
    {
        var body = ConsumptionReceiptFormatter.BuildLines(receipt);
        var title = $"Consumo — {receipt.Label ?? $"Mesa {receipt.TableNumber:00}"}";
        var settings = _printerSettings.Settings;

        if (settings.Mode == PrinterMode.EscPosTcp)
        {
            try
            {
                SendEscPosText(settings.TcpHost, settings.TcpPort, body, bigHeader: true);
                return;
            }
            catch (Exception ex)
            {
                // fallback Windows
                AppLog.Warn("Print", $"ESC/POS {settings.TcpHost}:{settings.TcpPort} falhou no recibo; usando impressora Windows", ex);
            }
        }

        PrintViaWindows(title, body, settings.WindowsPrinterName, showDialog: false);
    }

    /// <summary>Comanda de entrega (cliente, endereço, itens, total e entregador).</summary>
    public void PrintDeliveryTicket(IReadOnlyList<string> body, string number)
    {
        var settings = _printerSettings.Settings;

        if (settings.Mode == PrinterMode.EscPosTcp)
        {
            try
            {
                SendEscPosText(settings.TcpHost, settings.TcpPort, body);
                return;
            }
            catch (Exception ex)
            {
                AppLog.Warn("Print", $"ESC/POS {settings.TcpHost}:{settings.TcpPort} falhou na comanda de entrega; usando impressora Windows", ex);
            }
        }

        if (!TryPrintSilent($"Entrega {number}", body, settings.WindowsPrinterName))
            throw new InvalidOperationException("Nenhuma impressora disponível para a comanda de entrega.");
    }

    public void PrintKitchenTicket(string header, IEnumerable<KitchenTicketLine> lines, string? waiter = null)
    {
        var settings = _printerSettings.Settings;
        var body = BuildKitchenLines(header, lines, waiter);

        if (settings.Mode == PrinterMode.EscPosTcp)
        {
            try
            {
                SendEscPosTcp(settings.TcpHost, settings.TcpPort, header, lines, waiter);
                return;
            }
            catch (Exception ex)
            {
                // Sem ESC/POS disponível — tenta Windows
                AppLog.Warn("Print", $"ESC/POS {settings.TcpHost}:{settings.TcpPort} falhou na cozinha ({header}); usando impressora Windows", ex);
            }
        }

        PrintViaWindows($"COZINHA — {header}", body, settings.WindowsPrinterName, showDialog: false);
    }

    public void TestPrint()
    {
        var settings = _printerSettings.Settings;
        var lines = BuildKitchenLines(
            "TESTE",
            [new KitchenTicketLine("Item teste", 1, "config ok")],
            "Sistema");

        if (settings.Mode == PrinterMode.EscPosTcp)
        {
            try
            {
                SendEscPosTcp(settings.TcpHost, settings.TcpPort, "TESTE",
                    [new KitchenTicketLine("Item teste", 1, "config ok")], "Sistema");
                MessageBox.Show("Teste enviado para a impressora ESC/POS.", "Impressão",
                    MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }
            catch (Exception ex)
            {
                MessageBox.Show($"Falha ESC/POS: {ex.Message}", "Impressão",
                    MessageBoxButton.OK, MessageBoxImage.Warning);
            }
        }

        if (!TryPrintSilent("COZINHA — TESTE", lines, settings.WindowsPrinterName))
        {
            MessageBox.Show(
                "Nenhuma impressora encontrada neste Windows.\n\n" +
                "Instale uma impressora (ou use modo ESC/POS TCP em Retaguarda) para imprimir cupons.",
                "Impressão",
                MessageBoxButton.OK,
                MessageBoxImage.Information);
        }
        else
        {
            MessageBox.Show("Teste enviado para a impressora Windows.", "Impressão",
                MessageBoxButton.OK, MessageBoxImage.Information);
        }
    }

    /// <summary>Mesmo layout tipográfico enviado à impressora de cozinha.</summary>
    public static IReadOnlyList<string> FormatKitchenTicket(
        string header,
        IEnumerable<KitchenTicketLine> lines,
        string? waiter = null) =>
        BuildKitchenLines(header, lines, waiter).ToList();

    public static IReadOnlyList<string> SampleKitchenTicket() =>
        FormatKitchenTicket(
            "MESA 5  PEDIDO #2",
            [
                new KitchenTicketLine("Picanha (porção)", 1, "ao ponto"),
                new KitchenTicketLine("Farofa bacon", 1),
                new KitchenTicketLine("Água sem gás", 2),
            ],
            "João");

    public static ConsumptionReceipt SampleConsumptionReceipt(string? storeName = null)
    {
        var closed = DateTime.Now;
        var opened = closed.AddHours(-1).AddMinutes(-12);
        var lines = new List<ConsumptionLine>
        {
            new("Picanha (porção)", 1, 89.90m, 89.90m),
            new("Farofa bacon", 1, 18.00m, 18.00m),
            new("Água sem gás", 2, 6.00m, 12.00m),
        };
        var subtotal = lines.Sum(l => l.LineTotal);
        const decimal fee = 12.50m;
        const decimal discount = 5.00m;
        return new ConsumptionReceipt
        {
            StoreName = string.IsNullOrWhiteSpace(storeName) ? "GrillFlow" : storeName.Trim(),
            TableNumber = 5,
            WaiterName = "João",
            CustomerName = "Mesa família",
            OpenedAt = opened,
            ClosedAt = closed,
            GuestCount = 2,
            Lines = lines,
            Subtotal = subtotal,
            ServiceFee = fee,
            Discount = discount,
            Total = subtotal + fee - discount,
            PaymentMethodName = "PIX",
        };
    }

    private static IEnumerable<string> BuildKitchenLines(
        string header,
        IEnumerable<KitchenTicketLine> lines,
        string? waiter)
    {
        yield return header;
        yield return DateTime.Now.ToString("g");
        if (!string.IsNullOrWhiteSpace(waiter))
            yield return $"Garçom: {waiter}";
        yield return new string('-', 32);
        foreach (var line in lines)
        {
            yield return $"{line.Qty}x {line.Name}";
            if (!string.IsNullOrWhiteSpace(line.Obs))
                yield return $"  obs: {line.Obs}";
        }
        yield return new string('-', 32);
    }

    private static void PrintViaWindows(
        string title,
        IEnumerable<string> lines,
        string? preferredPrinter = null,
        bool showDialog = false)
    {
        _ = showDialog; // mantido por compatibilidade; nunca abre diálogo vazio do Windows
        TryPrintSilent(title, lines, preferredPrinter);
    }

    private static bool TryPrintSilent(string title, IEnumerable<string> lines, string? preferredPrinter = null)
    {
        var doc = new FlowDocument
        {
            FontFamily = new FontFamily("Consolas"),
            FontSize = 11,
            PagePadding = new Thickness(8),
            PageWidth = 280,
        };
        doc.Blocks.Add(new Paragraph(new Run(title))
        {
            FontWeight = FontWeights.Bold,
            FontSize = 13,
            TextAlignment = TextAlignment.Center,
        });
        foreach (var line in lines)
        {
            doc.Blocks.Add(new Paragraph(new Run(line))
            {
                Margin = new Thickness(0),
                LineHeight = 14,
            });
        }
        try
        {
            var pd = new PrintDialog();
            if (!string.IsNullOrWhiteSpace(preferredPrinter))
            {
                try
                {
                    var server = new LocalPrintServer();
                    pd.PrintQueue = server.GetPrintQueue(preferredPrinter);
                }
                catch (Exception ex)
                {
                    // cai na padrão
                    AppLog.Warn("Print", $"Impressora '{preferredPrinter}' indisponível; usando a padrão", ex);
                }
            }

            if (pd.PrintQueue == null)
            {
                var server = new LocalPrintServer();
                pd.PrintQueue = server.DefaultPrintQueue;
            }

            if (pd.PrintQueue == null)
                return false;

            pd.PrintDocument(((IDocumentPaginatorSource)doc).DocumentPaginator, title);
            return true;
        }
        catch (Exception ex)
        {
            AppLog.Error("Print", $"Falha ao imprimir '{title}' no Windows", ex);
            return false;
        }
    }

    private static void SendEscPosText(string host, int port, IEnumerable<string> lines, bool bigHeader = false)
    {
        var ms = new MemoryStream();
        void WriteRaw(params byte[] data) => ms.Write(data, 0, data.Length);
        void WriteText(string text)
        {
            var encoded = Encoding.GetEncoding("IBM860").GetBytes(text + "\n");
            ms.Write(encoded, 0, encoded.Length);
        }

        WriteRaw(0x1B, 0x40); // init
        var first = true;
        foreach (var line in lines)
        {
            if (first && bigHeader && line.Contains('★', StringComparison.Ordinal))
            {
                WriteRaw(0x1B, 0x21, 0x30); // double size
                WriteText(line.Trim());
                WriteRaw(0x1B, 0x21, 0x00);
                first = false;
                continue;
            }
            first = false;
            WriteText(line);
        }
        WriteText("");
        WriteText("");
        WriteRaw(0x1D, 0x56, 0x00); // cut
        using var client = new TcpClient();
        client.Connect(host, port);
        using var stream = client.GetStream();
        var bytes = ms.ToArray();
        stream.Write(bytes, 0, bytes.Length);
        stream.Flush();
    }

    private static void SendEscPosTcp(
        string host,
        int port,
        string header,
        IEnumerable<KitchenTicketLine> lines,
        string? waiter)
    {
        var bytes = BuildEscPosBytes(header, lines, waiter);
        using var client = new TcpClient();
        client.Connect(host, port);
        using var stream = client.GetStream();
        stream.Write(bytes, 0, bytes.Length);
        stream.Flush();
    }

    private static byte[] BuildEscPosBytes(
        string header,
        IEnumerable<KitchenTicketLine> lines,
        string? waiter)
    {
        var ms = new MemoryStream();
        void WriteRaw(params byte[] data) => ms.Write(data, 0, data.Length);
        void WriteText(string text)
        {
            var encoded = Encoding.GetEncoding("IBM860").GetBytes(text + "\n");
            ms.Write(encoded, 0, encoded.Length);
        }

        WriteRaw(0x1B, 0x40);
        WriteRaw(0x1B, 0x21, 0x30);
        WriteText($"COZINHA {header}");
        WriteRaw(0x1B, 0x21, 0x00);
        WriteText(DateTime.Now.ToString("g"));
        if (!string.IsNullOrWhiteSpace(waiter))
            WriteText($"Garcom: {waiter}");
        WriteText(new string('-', 32));
        foreach (var line in lines)
        {
            WriteText($"{line.Qty}x {line.Name}");
            if (!string.IsNullOrWhiteSpace(line.Obs))
                WriteText($"  obs: {line.Obs}");
        }
        WriteText(new string('-', 32));
        WriteText("");
        WriteRaw(0x1D, 0x56, 0x00);
        return ms.ToArray();
    }
}
