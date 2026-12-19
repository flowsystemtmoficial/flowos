using System.Windows;
using GrillFlow.App.ViewModels;
using GrillFlow.App.Views;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Services;

/// <summary>Abre a janela de detalhes do acerto de um garçom.</summary>
public sealed class WaiterDetailsDialog
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private readonly PrintService _print;

    public WaiterDetailsDialog(GrillApiService api, IDialogService dialogs, PrintService print)
    {
        _api = api;
        _dialogs = dialogs;
        _print = print;
    }

    /// <summary>true se o acerto foi pago (a lista deve recarregar).</summary>
    public bool Show(string waiter, string fromIso, string toIso)
    {
        var vm = new WaiterDetailsViewModel(_api, _dialogs, _print, waiter, fromIso, toIso);
        var window = new WaiterDetailsWindow(vm) { Owner = Application.Current?.MainWindow };
        window.ShowDialog();
        return vm.Settled;
    }
}
