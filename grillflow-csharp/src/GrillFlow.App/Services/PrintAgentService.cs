using GrillFlow.Core.Logging;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Services;

public sealed class PrintAgentService
{
    private readonly GrillApiService _api;
    private readonly PrintService _print;
    private readonly BrandingService _branding;
    private System.Windows.Threading.DispatcherTimer? _timer;
    private bool _busy;
    private readonly PrinterSettingsService _printerSettings;
    /// <summary>Jobs que já saíram no papel: se o ack se perder, confirma de novo sem reimprimir.</summary>
    private readonly HashSet<string> _printed = [];

    public PrintAgentService(GrillApiService api, PrintService print, BrandingService branding,
        PrinterSettingsService printerSettings)
    {
        _printerSettings = printerSettings;
        _api = api;
        _print = print;
        _branding = branding;
    }

    /// <summary>Disparado quando um job de impressão falha (mensagem do erro) — alimenta o sino do header.</summary>
    public event Action<string>? JobFailed;

    public void Start()
    {
        if (_timer != null) return;
        _timer = new System.Windows.Threading.DispatcherTimer
        {
            Interval = TimeSpan.FromSeconds(2),
        };
        _timer.Tick += async (_, _) => await PollAsync();
        _timer.Start();
        _ = PollAsync();
    }

    public void Stop()
    {
        if (_timer == null) return;
        _timer.Stop();
        _timer = null;
    }

    private async Task PollAsync()
    {
        // Só o PC marcado como impressor tira pedidos da fila.
        if (_busy || !_printerSettings.Settings.PrintRemoteOrders) return;
        _busy = true;
        try
        {
            var jobs = await _api.ClaimPrintJobsAsync(5);
            foreach (var job in jobs)
                await PrintAndAckAsync(job);
        }
        catch (Exception ex)
        {
            // PC offline ou API fora — tenta de novo no próximo tick (só registra se não for rede)
            // 401: o ConvexClient já registrou e encerrou a sessão
            if (!GrillFlow.Offline.NetworkErrors.IsTransient(ex) &&
                ex is not GrillFlow.Core.Api.ConvexApiException { StatusCode: 401 })
                AppLog.Warn("PrintAgent", "Falha ao buscar/imprimir jobs", ex);
        }
        finally
        {
            _busy = false;
        }
    }

    private async Task PrintAndAckAsync(PrintJob job)
    {
        try
        {
            if (!_printed.Contains(job.Id))
            {
                if (job.IsReceipt)
                    await PrintReceiptAsync(job);
                else
                    await PrintKitchenAsync(job);
                _printed.Add(job.Id);
            }

            await _api.AckPrintJobAsync(job.Id, printed: true);
        }
        catch (Exception ex)
        {
            JobFailed?.Invoke(ex.Message);
            try
            {
                await _api.AckPrintJobAsync(job.Id, printed: false, error: ex.Message);
            }
            catch (Exception ackEx)
            {
                // ack falhou — o claim reprocessa em 2 minutos
                AppLog.Warn("PrintAgent", $"Ack do job {job.Id} falhou", ackEx);
            }
        }
    }

    private async Task PrintKitchenAsync(PrintJob job)
    {
        var payload = job.Payload;
        var header = string.IsNullOrWhiteSpace(payload.Header)
            ? (payload.TableNumber > 0 ? $"Mesa {payload.TableNumber}" : "COZINHA")
            : payload.Header!;
        var lines = await ResolveKitchenLinesAsync(payload);
        var result = await _print.PrintKitchenTicketAsync(header, lines, payload.ResolvedWaiter);
        if (!result.Printed)
            throw new InvalidOperationException(result.Warning ?? "A comanda não foi impressa.");
        if (result.Warning != null)
            JobFailed?.Invoke(result.Warning);
    }

    private async Task PrintReceiptAsync(PrintJob job)
    {
        var p = job.Payload;
        var lines = await ResolveReceiptLinesAsync(p);
        var subtotal = p.Subtotal != 0 ? p.Subtotal : lines.Sum(l => l.LineTotal);
        var total = p.Total != 0 ? p.Total : subtotal + p.ServiceFee - p.Discount;
        var printed = _print.PrintConsumptionReceipt(new ConsumptionReceipt
        {
            StoreName = string.IsNullOrWhiteSpace(p.StoreName) ? (_branding.AppName ?? "GrillFlow") : p.StoreName!,
            TableNumber = p.TableNumber,
            CustomerName = p.CustomerName,
            WaiterName = p.ResolvedWaiter,
            OpenedAt = p.OpenedAt,
            GuestCount = p.GuestCount > 0 ? p.GuestCount : 1,
            Lines = lines,
            Subtotal = subtotal,
            ServiceFee = p.ServiceFee,
            Discount = p.Discount,
            Total = total,
            PaymentMethodName = p.PaymentMethodName,
        });
        if (!printed)
            throw new InvalidOperationException("A conta não foi impressa: nenhuma impressora respondeu.");
    }

    private async Task<List<KitchenTicketLine>> ResolveKitchenLinesAsync(PrintJobPayload payload)
    {
        var fromJob = payload.Lines
            .Where(l => !string.IsNullOrWhiteSpace(l.Name))
            .Select(l => new KitchenTicketLine(l.Name, Math.Max(1, (int)l.Qty), l.Obs))
            .ToList();
        if (fromJob.Count > 0 || payload.TableNumber <= 0)
            return fromJob;

        var items = await LoadTableItemsAsync(payload.TableNumber);
        return items
            .Select(i => new KitchenTicketLine(
                string.IsNullOrWhiteSpace(i.Nome) ? "Item" : i.Nome,
                Math.Max(1, i.EffectiveQty),
                GrillFlow.Core.Models.MenuOptionRules.KitchenNote(i.Opcoes, i.Observacao)))
            .ToList();
    }

    private async Task<List<ConsumptionLine>> ResolveReceiptLinesAsync(PrintJobPayload payload)
    {
        var fromJob = payload.Lines
            .Where(l => !string.IsNullOrWhiteSpace(l.Name))
            .Select(l =>
            {
                var qty = Math.Max(1, (int)l.Qty);
                var unit = l.UnitPrice;
                var total = l.LineTotal != 0 ? l.LineTotal : unit * qty;
                return new ConsumptionLine(l.Name, qty, unit, total);
            })
            .ToList();
        if (fromJob.Count > 0 || payload.TableNumber <= 0)
            return fromJob;

        var items = await LoadTableItemsAsync(payload.TableNumber);
        return items
            .Select(i => new ConsumptionLine(
                string.IsNullOrWhiteSpace(i.Nome) ? "Item" : i.Nome,
                Math.Max(1, i.EffectiveQty),
                i.Preco,
                i.LineTotal))
            .ToList();
    }

    private async Task<List<OrderLineItem>> LoadTableItemsAsync(int tableNumber)
    {
        try
        {
            var orders = await _api.GetActiveOrdersAsync();
            return orders
                .Where(o => o.TableNumber == tableNumber)
                .SelectMany(o => o.ParsedItems())
                .ToList();
        }
        catch (Exception ex)
        {
            AppLog.Warn("PrintAgent", $"Não carregou itens da mesa {tableNumber}", ex);
            return [];
        }
    }
}
