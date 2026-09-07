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

    public PrintAgentService(GrillApiService api, PrintService print, BrandingService branding)
    {
        _api = api;
        _print = print;
        _branding = branding;
    }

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
        if (_busy) return;
        _busy = true;
        try
        {
            var jobs = await _api.ClaimPrintJobsAsync(5);
            foreach (var job in jobs)
                await PrintAndAckAsync(job);
        }
        catch
        {
            // PC offline ou API fora — tenta de novo no próximo tick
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
            if (job.IsReceipt)
                PrintReceipt(job);
            else
                PrintKitchen(job);

            await _api.AckPrintJobAsync(job.Id, printed: true);
        }
        catch (Exception ex)
        {
            try
            {
                await _api.AckPrintJobAsync(job.Id, printed: false, error: ex.Message);
            }
            catch
            {
                // ack falhou — o claim reprocessa em 2 minutos
            }
        }
    }

    private void PrintKitchen(PrintJob job)
    {
        var payload = job.Payload;
        var header = string.IsNullOrWhiteSpace(payload.Header)
            ? (payload.TableNumber > 0 ? $"Mesa {payload.TableNumber}" : "COZINHA")
            : payload.Header!;
        var lines = payload.Lines.Select(l => new KitchenTicketLine(l.Name, Math.Max(1, (int)l.Qty), l.Obs));
        _print.PrintKitchenTicket(header, lines, payload.ResolvedWaiter);
    }

    private void PrintReceipt(PrintJob job)
    {
        var p = job.Payload;
        var lines = p.Lines.Select(l => new ConsumptionLine(
            l.Name,
            Math.Max(1, (int)l.Qty),
            l.UnitPrice,
            l.LineTotal != 0 ? l.LineTotal : l.UnitPrice * Math.Max(1, (int)l.Qty))).ToList();
        var subtotal = p.Subtotal != 0 ? p.Subtotal : lines.Sum(l => l.LineTotal);
        var total = p.Total != 0 ? p.Total : subtotal + p.ServiceFee - p.Discount;
        _print.PrintConsumptionReceipt(new ConsumptionReceipt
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
    }
}
