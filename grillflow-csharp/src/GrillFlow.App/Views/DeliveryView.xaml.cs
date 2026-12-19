using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Views;

/// <summary>Quadro de pedidos. A tela se atualiza sozinha enquanto está visível.</summary>
public partial class DeliveryView : UserControl
{
    private static readonly TimeSpan RefreshEvery = TimeSpan.FromSeconds(20);

    private readonly DispatcherTimer _refresh = new() { Interval = RefreshEvery };

    public DeliveryView()
    {
        InitializeComponent();
        _refresh.Tick += (_, _) =>
        {
            // Não recarrega por cima de uma ação em andamento nem de um editor aberto.
            if (DataContext is DeliveryViewModel { IsBusy: false, IsOrdering: false } vm && IsVisible)
                vm.LoadCommand.Execute(null);
        };
        DataContextChanged += (_, e) =>
        {
            if (e.OldValue is DeliveryViewModel old) old.FocusCustomerSearchRequested -= FocusSearch;
            if (e.NewValue is DeliveryViewModel vm) vm.FocusCustomerSearchRequested += FocusSearch;
        };
        Loaded += (_, _) => _refresh.Start();
        Unloaded += (_, _) => _refresh.Stop();
    }

    private void FocusSearch() => Dispatcher.BeginInvoke(() =>
    {
        CustomerBox.Focus();
        CustomerBox.SelectAll();
    });
}
