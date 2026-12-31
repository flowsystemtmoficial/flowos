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

/// <summary>Warning preenchido = algo a avisar (não saiu, ou saiu em outra impressora).</summary>
public sealed record KitchenPrintResult(bool Printed, string? Warning = null, bool Cancelled = false);

public sealed class PrintService
{
    private readonly PrinterSettingsService _printerSettings;

    private readonly IDialogService _dialogs;

    public PrintService(PrinterSettingsService printerSettings, IDialogService dialogs)
    {
        _printerSettings = printerSettings;
        _dialogs = dialogs;
    }

    // Os métodos Print* com preview: true (cliques de "Imprimir") mostram antes o que vai sair e devolvem
    // false se o operador cancelou ou se nada saiu. Sem preview são as impressões automáticas.

    private bool Confirmed(string title, IEnumerable<string> paper) =>
        _dialogs.ShowReceiptPreview(title, paper, canPrint: true);

    /// <summary>Impressora Windows; numa impressão pedida pelo operador, avisa se não saiu.</summary>
    private bool PrintOnWindows(string title, IEnumerable<string> lines, string? printer, bool preview)
    {
        // Sem diálogo do Windows: neste PC muitas vezes não há impressora e ele abre tela vazia.
        var printed = TryPrintSilent(title, lines, printer);
        if (!printed && preview)
            _dialogs.Info("Nada foi impresso: nenhuma impressora disponível neste computador.", "Impressão");
        return printed;
    }

    public bool PrintReceipt(string title, IEnumerable<string> lines, bool preview = false)
    {
        var body = lines.ToList();
        if (preview && !Confirmed(title, body.Prepend(title))) return false;
        return PrintOnWindows(title, body, null, preview);
    }

    public bool PrintConsumptionReceipt(ConsumptionReceipt receipt, bool preview = false)
    {
        var body = ConsumptionReceiptFormatter.BuildLines(receipt);
        var title = $"Consumo — {receipt.Label ?? $"Mesa {receipt.TableNumber:00}"}";
        var settings = _printerSettings.Settings;

        if (preview && !Confirmed(title, settings.Mode == PrinterMode.EscPosTcp ? body : body.Prepend(title)))
            return false;

        if (settings.Mode == PrinterMode.EscPosTcp)
        {
            try
            {
                SendEscPosText(settings.TcpHost, settings.TcpPort, body, bigHeader: true);
                return true;
            }
            catch (Exception ex)
            {
                // fallback Windows
                AppLog.Warn("Print", $"ESC/POS {settings.TcpHost}:{settings.TcpPort} falhou no recibo; usando impressora Windows", ex);
            }
        }

        return PrintOnWindows(title, body, settings.WindowsPrinterName, preview);
    }

    /// <summary>Comanda de entrega (cliente, endereço, itens, total e entregador).</summary>
    public bool PrintDeliveryTicket(IReadOnlyList<string> body, string number, bool preview = false)
    {
        var settings = _printerSettings.Settings;
        var title = $"Entrega {number}";
        if (preview && !Confirmed(title, settings.Mode == PrinterMode.EscPosTcp ? body : body.Prepend(title)))
            return false;

        if (settings.Mode == PrinterMode.EscPosTcp)
        {
            try
            {
                SendEscPosText(settings.TcpHost, settings.TcpPort, body);
                return true;
            }
            catch (Exception ex)
            {
                AppLog.Warn("Print", $"ESC/POS {settings.TcpHost}:{settings.TcpPort} falhou na comanda de entrega; usando impressora Windows", ex);
            }
        }

        if (!TryPrintSilent(title, body, settings.WindowsPrinterName))
            throw new InvalidOperationException("Nenhuma impressora disponível para a comanda de entrega.");
        return true;
    }

    /// <summary>Comanda de cozinha. A rede é enviada fora da thread da tela; o resultado diz se saiu.</summary>
    public async Task<KitchenPrintResult> PrintKitchenTicketAsync(string header, IEnumerable<KitchenTicketLine> lines,
        string? waiter = null, bool preview = false)
    {
        var settings = _printerSettings.Settings;
        var items = lines.ToList();
        var now = DateTime.Now;
        var escPos = settings.Mode == PrinterMode.EscPosTcp;
        var title = $"COZINHA — {header}";
        var body = BuildKitchenLines(header, items, waiter, now).ToList();
        var escPosLines = BuildEscPosKitchenLines(header, items, waiter, now).ToList();
        string? warning = null;

        if (preview && !Confirmed(title, escPos ? escPosLines : body.Prepend(title)))
            return new KitchenPrintResult(false, Cancelled: true);

        if (escPos)
        {
            try
            {
                var bytes = BuildEscPosBytes(escPosLines);
                var (host, port) = (settings.TcpHost, settings.TcpPort);
                await Task.Run(() => SendTcp(host, port, bytes));
                return new KitchenPrintResult(true);
            }
            catch (Exception ex)
            {
                // Sem ESC/POS disponível — tenta Windows, mas avisa
                AppLog.Warn("Print", $"ESC/POS {settings.TcpHost}:{settings.TcpPort} falhou na cozinha ({header}); usando impressora Windows", ex);
                warning = $"A impressora de rede {settings.TcpHost}:{settings.TcpPort} não respondeu. " +
                          $"O pedido ({header}) saiu na impressora do Windows: confira se chegou à cozinha.";
            }
        }

        if (!TryPrintSilent(title, body, settings.WindowsPrinterName, out var printerWarning))
            return new KitchenPrintResult(false, $"Pedido NÃO impresso na cozinha ({header}): nenhuma impressora respondeu.");

        return new KitchenPrintResult(true, warning ?? printerWarning);
    }

    /// <summary>Impressão automática do pedido lançado neste PC: respeita a opção e avisa se não saiu.</summary>
    public async Task PrintKitchenIfEnabledAsync(string header, IEnumerable<KitchenTicketLine> lines, string? waiter = null)
    {
        if (!_printerSettings.Settings.AutoPrintKitchen) return;

        KitchenPrintResult result;
        try
        {
            result = await PrintKitchenTicketAsync(header, lines, waiter);
        }
        catch (Exception ex)
        {
            AppLog.Error("Print", $"Falha na comanda de cozinha ({header})", ex);
            result = new KitchenPrintResult(false, $"Pedido NÃO impresso na cozinha ({header}): {ex.Message}");
        }

        if (result.Warning != null)
            _dialogs.Info($"{result.Warning}\n\nO pedido foi registrado. Avise a cozinha se preciso.", "Impressão");
    }

    public void TestPrint()
    {
        var settings = _printerSettings.Settings;
        var escPos = settings.Mode == PrinterMode.EscPosTcp;
        var now = DateTime.Now;
        KitchenTicketLine[] items = [new KitchenTicketLine("Item teste", 1, "config ok")];
        var lines = BuildKitchenLines("TESTE", items, "Sistema", now).ToList();
        var escPosLines = BuildEscPosKitchenLines("TESTE", items, "Sistema", now).ToList();
        const string title = "COZINHA — TESTE";

        if (!Confirmed(title, escPos ? escPosLines : lines.Prepend(title))) return;

        if (escPos)
        {
            try
            {
                SendTcp(settings.TcpHost, settings.TcpPort, BuildEscPosBytes(escPosLines));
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

        if (!TryPrintSilent(title, lines, settings.WindowsPrinterName))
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
        BuildKitchenLines(header, lines, waiter, DateTime.Now).ToList();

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
        string? waiter,
        DateTime now)
    {
        yield return header;
        yield return now.ToString("g");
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

    private static bool TryPrintSilent(string title, IEnumerable<string> lines, string? preferredPrinter = null) =>
        TryPrintSilent(title, lines, preferredPrinter, out _);

    private static bool TryPrintSilent(string title, IEnumerable<string> lines, string? preferredPrinter,
        out string? warning)
    {
        warning = null;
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
                    warning = $"A impressora '{preferredPrinter}' não foi encontrada. " +
                              $"'{title}' saiu na impressora padrão do Windows.";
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
        WriteRaw(0x1B, 0x74, 0x03); // página de código PC860 (acentos em português)
        var first = true;
        foreach (var line in lines)
        {
            if (first && bigHeader)
            {
                // Nome da loja em destaque; nome longo só em altura dupla para não quebrar a linha.
                var name = line.Trim();
                WriteRaw(0x1B, 0x21, (byte)(name.Length > 21 ? 0x10 : 0x30));
                WriteText(name);
                WriteRaw(0x1B, 0x21, 0x00);
                first = false;
                continue;
            }
            first = false;
            WriteText(line);
        }
        for (var i = 0; i < FeedLinesBeforeCut; i++) WriteText("");
        WriteRaw(0x1D, 0x56, 0x00); // cut
        SendTcp(host, port, ms.ToArray());
    }

    private const int FeedLinesBeforeCut = 4;

    /// <summary>Envia à impressora de rede com tempo limite: desligada não pode travar o PDV.</summary>
    private static void SendTcp(string host, int port, byte[] bytes)
    {
        using var client = new TcpClient();
        if (!client.ConnectAsync(host, port).Wait(TimeSpan.FromSeconds(3)))
            throw new TimeoutException($"A impressora {host}:{port} não respondeu.");
        client.SendTimeout = 5000;
        using var stream = client.GetStream();
        stream.Write(bytes, 0, bytes.Length);
        stream.Flush();
    }

    /// <summary>Texto da comanda de cozinha em ESC/POS; a primeira linha sai em corpo duplo.</summary>
    private static IEnumerable<string> BuildEscPosKitchenLines(
        string header,
        IEnumerable<KitchenTicketLine> lines,
        string? waiter,
        DateTime now)
    {
        yield return $"COZINHA {header}";
        yield return now.ToString("g");
        if (!string.IsNullOrWhiteSpace(waiter))
            yield return $"Garcom: {waiter}";
        yield return new string('-', 32);
        foreach (var line in lines)
        {
            yield return $"{line.Qty}x {line.Name}";
            if (!string.IsNullOrWhiteSpace(line.Obs))
                yield return $"  obs: {line.Obs}";
        }
        yield return new string('-', 32);
    }

    private static byte[] BuildEscPosBytes(IReadOnlyList<string> lines)
    {
        var ms = new MemoryStream();
        void WriteRaw(params byte[] data) => ms.Write(data, 0, data.Length);
        void WriteText(string text)
        {
            var encoded = Encoding.GetEncoding("IBM860").GetBytes(text + "\n");
            ms.Write(encoded, 0, encoded.Length);
        }

        WriteRaw(0x1B, 0x40);
        WriteRaw(0x1B, 0x74, 0x03); // PC860
        WriteRaw(0x1B, 0x21, 0x30);
        WriteText(lines[0]);
        WriteRaw(0x1B, 0x21, 0x00);
        foreach (var line in lines.Skip(1))
            WriteText(line);
        for (var i = 0; i < FeedLinesBeforeCut; i++) WriteText("");
        WriteRaw(0x1D, 0x56, 0x00);
        return ms.ToArray();
    }
}
