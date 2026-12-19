using System.Windows;
using GrillFlow.App.ViewModels;
using GrillFlow.App.Views;
using GrillFlow.Core.Services;

namespace GrillFlow.App.Services;

/// <summary>Abre a janela de detalhes do acerto de um entregador.</summary>
public sealed class DriverDetailsDialog
{
    private readonly GrillApiService _api;
    private readonly IDialogService _dialogs;
    private readonly PrintService _print;

    public DriverDetailsDialog(GrillApiService api, IDialogService dialogs, PrintService print)
    {
        _api = api;
        _dialogs = dialogs;
        _print = print;
    }

    /// <summary>true se o acerto foi pago (a lista deve recarregar).</summary>
    public bool Show(string driver, string fromIso, string toIso)
    {
        var vm = new DriverDetailsViewModel(_api, _dialogs, _print, driver, fromIso, toIso);
        var window = new DriverDetailsWindow(vm) { Owner = Application.Current?.MainWindow };
        window.ShowDialog();
        return vm.Settled;
    }
}
