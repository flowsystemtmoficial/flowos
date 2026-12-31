using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.ViewModels;
using GrillFlow.Core.Models;

namespace GrillFlow.App.Views;

public partial class MesasView : UserControl
{
    public MesasView()
    {
        InitializeComponent();
        Loaded += MesasView_OnLoaded;
        Unloaded += MesasView_OnUnloaded;
        DataContextChanged += (_, args) =>
        {
            if (args.OldValue is MesasViewModel oldVm)
                oldVm.StopLiveRefresh();
        };
    }

    private async void MesasView_OnLoaded(object sender, System.Windows.RoutedEventArgs e)
    {
        if (DataContext is not MesasViewModel vm) return;
        if (vm.LoadCommand is IAsyncRelayCommand asyncCmd)
            await asyncCmd.ExecuteAsync(null);
        else if (vm.LoadCommand.CanExecute(null))
            vm.LoadCommand.Execute(null);
        // Se saiu da tela durante a carga, o Unloaded já passou: um timer criado agora nunca pararia.
        if (!IsLoaded || !ReferenceEquals(DataContext, vm)) return;
        vm.StartLiveRefresh();
    }

    private void MesasView_OnUnloaded(object sender, System.Windows.RoutedEventArgs e)
    {
        if (DataContext is MesasViewModel vm)
            vm.StopLiveRefresh();
    }

    private async void Ident_OnLostFocus(object sender, RoutedEventArgs e)
    {
        if (DataContext is MesasViewModel vm)
            await vm.SaveTableInfoCommand.ExecuteAsync(null);
    }

    private void Ident_OnKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter) return;
        // Tirar o foco dispara o LostFocus, que grava.
        Keyboard.ClearFocus();
        e.Handled = true;
    }

    private void More_OnClick(object sender, RoutedEventArgs e)
    {
        if (sender is not Button { ContextMenu: { } menu } btn) return;
        menu.PlacementTarget = btn;
        menu.IsOpen = true;
    }

    /// <summary>Um clique na mesa do mapa abre a mesa (e entra na tela da mesa).</summary>
    private async void Mesa_OnMouseLeftButtonUp(object sender, MouseButtonEventArgs e)
    {
        if (DataContext is not MesasViewModel vm) return;
        if ((sender as FrameworkElement)?.DataContext is not GrillTable table) return;
        e.Handled = true;
        await vm.OpenTableScreenCommand.ExecuteAsync(table);
    }
}
